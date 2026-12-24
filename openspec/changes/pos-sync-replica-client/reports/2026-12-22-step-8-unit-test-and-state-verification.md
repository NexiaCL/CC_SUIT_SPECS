# Step 8 Report - Unit Tests and State Verification (sections 7 to 11)

- Date: 2026-12-22
- Change: pos-sync-replica-client
- Agent: cc-pos-agent, lane par-ver (worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, head `4d2594d`)
- Two specs added in this lane sit in folders owned by other lanes (`features/checkout/` L7, `features/receipt/` L8): new files only, no edit of an existing file.
- Machine: shared with the three other parallel lanes; load average 55 to 75 during the runs. Node 22.22.3.

## Commands Executed
- `npm run test:unit --workspace @cc-suit/replica-client`
- `npm run terminal:test`
- the components of `verify:fast` listed in the report of `pos-terminal-local-store-sqlite` (same run, same results; the chain was not run as a whole)
- the mutation runs below: `npx jest --selectProjects unit --maxWorkers=2 <file>` in `packages/replica-client`

## Unit Test Results
- 8.1 No database is used by this change; the Docker slot script was not needed and no container was started.
- Targeted tests: replica-client 8 suites, 139 passed, 0 failed, 0 skipped (30 s). Terminal: 53 files, 508 passed, 0 failed, 0 skipped (36 s), including the `replica-status` specs (service, slot, providers).
- Broader suite: see the component list of the P02 report. Not green as a chain: `check:shared-drift` 1, `check:ownership` 1, root unit 9 suites failed; none is in this change's files (the diff of the branch against `par/base` touches `packages/replica-client/tests/freshness.test.ts`, the docs and four terminal specs only).
- Note: the lint warning `Unused eslint-disable directive` at `replica-status-slot.component.spec.ts:111` belongs to this change (a spec of the P03 slot); not fixed, a design rework of `apps/terminal` is in progress.

## Mutation spot check by hand (task 7.3)
| # | Rule | Mutation | Run | Result |
|---|---|---|---|---|
| 1 | Block level at the boundary | `ageSeconds >= blockAfterSeconds` to `>` in `freshness.ts` | `tests/freshness` | killed: 3 failed |
| 2 | Warn level at the boundary | `>= warnAfterSeconds` to `>` | `tests/freshness` | killed: 4 failed |
| 3 | A warn level still sells | `canSellAt` returns true for `FRESH` only | `tests/freshness` | killed: 4 failed |
| 4 | Bound of the hash retry | `HASH_RETRIES = 3` to `4` in `replica-client.ts` | `tests/apply-rule` | killed: 2 failed ("four bad pages give HASH_FAILED after 4 requests...") |
| 5 | A record needs `rowVersion` at least 1 | drop the `isCount(rowVersion, 1)` guard in `pages.ts` | `tests/apply-rule` | killed: 2 failed ("entry 300 of 500 with rowVersion 0 is INVALID_PAGE...") |
| 6 | A reset sets the applied sequence to the new label | `appliedSeq: page.label` to the held one | `tests/apply-rule` | killed: 4 failed (CURSOR_AHEAD, CURSOR_TOO_OLD, mid-page reset) |
| 7 | `behind` is never negative | drop `Math.max(0, ...)` in `checkHead` | `tests/freshness` | killed: 1 failed ("behind is 7, then 0 when the replica is ahead...") |
All restored; `git status` clean after each.

## State Verification
- Baseline: no store file is used (the in-memory fake); no leftover process; `git diff par/base -- vendor` empty.
- Post-test: the same, except the 26 generated `.js` files of the root unit run, removed (see the P02 report). State restored: Yes.

## Scenario to test map (task 7.2)
Mapping method: every scenario of `specs/*/spec.md` was matched to the test whose name and body best fit its WHEN and THEN lines (a scored name search, then by hand). Rows ending in `~` had a weak name match and were checked by hand against the WHEN/THEN text; the other rows were matched by name only and not re-read line by line. A scenario with no test of its own would be written `GAP`; there is none.

Rows where the first-pass name match was replaced by a hand-chosen test (13: Retry after a failed apply, Cursor moves only with its page, The fixtures verify, Killed after page 2, Token expired, Not a store id, Boundaries with the default policy, Block policy, Never synced, Truth table, Stale replica with the policy set, Age text, Keys).

| Capability | Scenario | Test (file:line, test name) |
|---|---|---|
| replica-apply-rule | Newer applies, equal and older do not | `packages/replica-client/tests/apply-rule.test.ts:11` "applies only newer rows: versions 4, 5 and 6 over 5 give records 1 and stale 2" |
| replica-apply-rule | Kill at every write | `packages/replica-client/tests/apply-rule.test.ts:55` "leaves the state as it was for n from 1 to 501, and a rerun applies 500" |
| replica-apply-rule | Retry after a failed apply | `packages/replica-client/tests/apply-rule.test.ts:55` "leaves the state as it was for n from 1 to 501, and a rerun applies 500" |
| replica-apply-rule | Cursor moves only with its page | `packages/replica-client/tests/apply-rule.test.ts:75` "the cursor stays at the first page when the second page fails" |
| replica-apply-rule | One bad page then a good one | `packages/replica-client/tests/apply-rule.test.ts:88` "one bad page then a good one is APPLIED with one rejected page and two requests" |
| replica-apply-rule | Four bad pages | `packages/replica-client/tests/apply-rule.test.ts:98` "four bad pages give HASH_FAILED after 4 requests and no state change" |
| replica-apply-rule | The fixtures verify | `packages/replica-client/tests/contract.test.ts:41` "snapshot-page then delta-page then tombstone-page" |
| replica-apply-rule | Three-page snapshot | `packages/replica-client/tests/apply-rule.test.ts:125` "pulls three pages into 1,500 records, ends in DELTA with appliedSeq 120 and no REPLICA_ record" |
| replica-apply-rule | Killed after page 2 | `packages/replica-client/tests/apply-rule.test.ts:145` "resumes from the stored token after a restart, not from the first page" |
| replica-apply-rule | Selling data before the snapshot ends | `packages/replica-client/tests/apply-rule.test.ts:125` "pulls three pages into 1,500 records, ends in DELTA with appliedSeq 120 and no REPLICA_ record" |
| replica-apply-rule | Delta with tombstones | `packages/replica-client/tests/apply-rule.test.ts:176` "stores 10 retirements as retired and findBarcodes skips them" |
| replica-apply-rule | Empty delta confirms freshness | `packages/replica-client/tests/apply-rule.test.ts:31` "an empty delta confirms freshness: UP_TO_DATE, appliedAt is the clock, replica unchanged" |
| replica-apply-rule | Too old | `packages/replica-client/tests/apply-rule.test.ts:211` "CURSOR_TOO_OLD applies over the held rows and the count never drops below 1,500" |
| replica-apply-rule | Cursor ahead | `packages/replica-client/tests/apply-rule.test.ts:238` "CURSOR_AHEAD lowers appliedSeq to the new label 90" ~ |
| replica-apply-rule | Inner page hash wrong | `packages/replica-client/tests/apply-rule.test.ts:247` "a wrong inner hash is retried by the bound and gives HASH_FAILED with no state change" |
| replica-apply-rule | 426 | `packages/replica-client/tests/apply-rule.test.ts:260` "426 gives UPDATE_REQUIRED, no change, status.updateRequired and selling continues" |
| replica-apply-rule | Header sent | `packages/replica-client/tests/http-transport.test.ts:71` "sends GET with Accept, the schema header and the authorize headers; authorize gets the path and an empty body" ~ |
| replica-apply-rule | Selling continues | `packages/replica-client/tests/apply-rule.test.ts:260` "426 gives UPDATE_REQUIRED, no change, status.updateRequired and selling continues" ~ |
| replica-apply-rule | Another store's page | `packages/replica-client/tests/apply-rule.test.ts:280` "another store page is STORE_MISMATCH and count() is unchanged" |
| replica-apply-rule | Bad record in the middle | `packages/replica-client/tests/apply-rule.test.ts:288` "entry 300 of 500 with rowVersion 0 is INVALID_PAGE and none of the 500 is stored" ~ |
| replica-apply-rule | Applied sequence lives in the cursor state | `packages/replica-client/tests/apply-rule.test.ts:21` "moves the cursor with the page and keeps the applied sequence in the cursor state" |
| replica-apply-rule | Differential run | `packages/replica-client/tests/differential.test.ts:55` "seed %s: 12 steps give the same rows and cursor after every step" |
| replica-apply-rule | Throttled | `packages/replica-client/tests/apply-rule.test.ts:339` "429 carries retryAfterSeconds from a whole-number Retry-After, and only then" |
| replica-apply-rule | Token expired | `packages/replica-client/tests/apply-rule.test.ts:331` "maps status %s to %s with no state change and no second request" |
| replica-apply-rule | Result carries no body | `packages/replica-client/tests/apply-rule.test.ts:348` "a serialised result holds no record data, cursor or token" ~ |
| replica-apply-rule | Fifty requests | `packages/replica-client/tests/apply-rule.test.ts:369` "50 requests during one run cause 2 runs" ~ |
| replica-apply-rule | Routes | `packages/replica-client/tests/http-transport.test.ts:52` "builds the three URLs with encoding" |
| replica-apply-rule | FetchLike is the port's fetch | `packages/replica-client/tests/http-transport.test.ts:156` "accepts the global fetch and the HttpPort fake, and is the port type" |
| replica-apply-rule | No LAN proof here | `packages/replica-client/tests/boundary.test.ts:40` "holds no LAN proof string and no key material name (3.1a)" |
| replica-apply-rule | Timeout | `packages/replica-client/tests/http-transport.test.ts:107` "aborts after timeoutMs when fetch never resolves" |
| replica-apply-rule | Oversize body | `packages/replica-client/tests/http-transport.test.ts:133` "refuses 16,777,217 bytes with the default cap" ~ |
| replica-apply-rule | Not a store id | `packages/replica-client/tests/http-transport.test.ts:146` "refuses the store id %j at construction" |
| replica-freshness-policy | Boundaries with the default policy | `packages/replica-client/tests/freshness.test.ts:23` "with warn only an age of %s s is %s" |
| replica-freshness-policy | Block policy | `packages/replica-client/tests/freshness.test.ts:31` "with a block policy an age of %s s is %s" |
| replica-freshness-policy | Never synced | `packages/replica-client/tests/freshness.test.ts:35` "is NEVER_SYNCED for an empty store and for a first snapshot in progress" |
| replica-freshness-policy | Clock behind the stored time | `packages/replica-client/tests/freshness.test.ts:44` "reports age 0 and clockSkew when the clock is behind" ~ |
| replica-freshness-policy | Truth table | `packages/replica-client/tests/freshness.test.ts:77` "after %s s with updateRequired set the level is %s and canSell %s, as without it" |
| replica-freshness-policy | Stale replica with the policy set | `packages/replica-client/tests/freshness.test.ts:65` "after %s s with a block policy: level %s, canSell %s, reason %s" |
| replica-freshness-policy | Stale replica with no block policy | `packages/replica-client/tests/freshness.test.ts:92` "a replica of 3 days with no block policy is WARN and can sell" |
| replica-freshness-policy | Behind by 7 | `packages/replica-client/tests/freshness.test.ts:122` "behind is 7, then 0 when the replica is ahead, and null before any head" |
| replica-freshness-policy | Head unreachable | `packages/replica-client/tests/freshness.test.ts:144` "maps head failures with the outcome table and rejects a malformed head" |
| replica-freshness-policy | Ahead of the head | `packages/replica-client/tests/freshness.test.ts:122` "behind is 7, then 0 when the replica is ahead, and null before any head" ~ |
| replica-freshness-policy | Shape | `packages/replica-client/tests/freshness.test.ts:153` "report has the three heartbeat keys, with 0 and the supported schema before any sync" ~ |
| replica-status-and-wiring | No client provided | `apps/terminal/src/app/features/replica-status/replica-status.service.spec.ts:33` "works without a client: NEVER_SYNCED, cannot sell, no throw" ~ |
| replica-status-and-wiring | Applied event refreshes | `apps/terminal/src/app/features/replica-status/replica-status.service.spec.ts:42` "updates its signals when the client reports an applied event" ~ |
| replica-status-and-wiring | Retry button | `apps/terminal/src/app/features/replica-status/replica-status.service.spec.ts:67` "retry calls requestSync once and is busy until it resolves" ~ |
| replica-status-and-wiring | Four levels | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:46` "uses four distinct icons and four distinct texts" |
| replica-status-and-wiring | Age text | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:61` "shows the age text for %s s" |
| replica-status-and-wiring | Update required | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:71` "adds a second line for update required and keeps the age" |
| replica-status-and-wiring | Loading state | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:78` "shows the loading text while the first sync runs, with no error" |
| replica-status-and-wiring | Failure with retry | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:84` "shows a visible failure and an enabled retry that calls requestSync" |
| replica-status-and-wiring | A failing slot is isolated | `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:109` "is isolated by the shell when it throws, and the other slots still render" |
| replica-status-and-wiring | Keys | `npm run check:i18n` (exit 0, output in the report) and the L2 lane check (orchestrator, task 12.1) |
| replica-status-and-wiring | Browser | `apps/terminal/src/app/features/replica-status/replica-status.providers.spec.ts:32` "gives the in-memory fake in the browser and never calls the opener" ~ |
| replica-status-and-wiring | Native | `apps/terminal/src/app/features/replica-status/replica-status.providers.spec.ts:40` "on a native platform opens the SQLite store with the production policy, the encryption and a keyed adapter" |
| replica-status-and-wiring | Native without encryption | `apps/terminal/src/app/features/replica-status/replica-status.providers.spec.ts:40` "on a native platform opens the SQLite store with the production policy, the encryption and a keyed adapter" |

Findings of the map: no scenario without a test. "Keys" is covered by `npm run check:i18n` (exit 0: "catalogues and templates are consistent"); the L2 lane check of that scenario is the orchestrator's (12.1). The earlier commit `a5565dc` had added the missing `canSell` tests (with `updateRequired`, with no block policy).

## Curl (9.1)
N/A: this change adds no HTTP endpoint or server. The transport is a client of the master's K4 routes and is tested with an injected fetch and the vendored fixtures. The optional `curl -i` against `GET /v1/stores/{storeId}/feed/head` was not run: no master (`../CC_SUIT_MAESTRA`) was running in this lane and the lane starts no container.

## Playwright scenarios written here, run in P23 (10.1, 10.2)
Scenario names from `specs/replica-status-and-wiring`: `Four levels`, `Age text`, `Update required`, `Loading state`, `Failure with retry`, `A failing slot is isolated`, `Native without encryption`. The spec files are not written: `apps/terminal/e2e/` is not inside the owned paths of this lane and no lane runs Playwright before wave 6; they are left to P23. Recorded: the specs are written nowhere yet and not run, and a trace must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment).

## Documentation (11.1 to 11.3)
- 11.1 `packages/replica-client/docs/replica-client.md` and 11.2 `apps/terminal/src/app/features/replica-status/README.md` (commit `b8a95e3`) checked against the code: factory names `createReplicaClient`, `createHttpFeedTransport`; ten outcomes; the policy default `{86400, null}` equals `DEFAULT_REPLICA_POLICY`; `canSell` is true for `FRESH` and `WARN`; the tokens `REPLICA_CLIENT`, `STATUS_SLOT`, `LOCAL_STORE` exist where the README says.
- 11.3 `design.md` of this change: no difference found; unchanged.

## Outcome
- Step 8 status: FAIL as the task defines completion (8.4 and 8.7 open); every targeted test of the change passes (139 replica-client, 508 terminal).
- Tasks ticked: 7.1, 7.2, 7.3, 8.1, 8.2, 8.3, 8.5, 8.6, 9.1, 10.1, 10.2, 11.1, 11.2, 11.3.
- Left open: **8.4** (`verify:fast` not run as a chain, components red outside this branch), **8.7** (depends on 8.4 as the lane applies it). The tests of the change itself pass (139 and 508, 0 failed).
- Blocking issues: none in this change.
