# Step 6 Report - Unit Tests and Database Verification (pure-code session, lane par2-p18)

- Date: 2026-12-22
- Change: pos-terminal-hint-heartbeat-client
- Agent: cc-pos-agent (Sonnet), worktree `.factory-worktrees/par/p18/CC_SUIT_POS`, branch `par/p18`, base `6c923bb`, commits `7cab080`, `315697b`, `cd9700b`, `55cbc50`
- Scope of this session: tasks.md sections 0 to 3, 5, 6 and the N/A of 7.1. Sections 4 (Angular feature and status slot), 8, 9 and 10 are open on purpose (design rework of the terminal in progress; wave 6; later session).

## Commands Executed
- `npx jest src/hint --selectProjects unit --maxWorkers=2` (in `packages/sync-core`)
- `npx tsc --noEmit -p tsconfig.json` and `-p tsconfig.browser.json` (in `packages/sync-core`, the browser profile compiles `src/hint`), `npx tsc --noEmit -p tsconfig.app.json` and `-p tsconfig.spec.json` (in `apps/terminal`)
- `npx eslint --config eslint.boundaries.config.mjs packages/sync-core/src/hint`
- `npm run typecheck`, `npm run lint --workspace @cc-suit/sync-core`, `npm run test:unit --workspace @cc-suit/sync-core`
- `npm run lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership`, `check:i18n` (the steps of `verify:fast` before its unit tests), then `npx jest --selectProjects unit --maxWorkers=2` at the root and `npm run terminal:test`
- `node scripts/check-lane-ownership.mjs L9 --base 6c923bb`
- Logs (outside the checkout): `.factory-worktrees/par/p18/logs/` (`p18-baseline.log`, `p18-verify-fast-final.log`, `p18-typecheck.log`, `p18-lint-synccore.log`, `p18-synccore-unit.log`, `p18-rest.log`)

## Unit Test Results
- Targeted (`src/hint`): 15 suites, 244 passed, 0 failed, 0 skipped.
- `@cc-suit/sync-core` unit (contract, client, conformance, hint): 79 suites, 1,066 tests passed, 0 failed, 0 skipped.
- Root unit project (E3 skeleton suites included: `workspaces`, `scripts`, `stubs`, `paths`, `ownership`): 55 suites, 2 failed, 53 passed; 638 tests passed, 2 failed, 3 skipped. The 2 failures are `tests/scaffold/workspaces.test.ts` (ENOENT on the sibling `CC_SUIT_MAESTRA/.nvmrc`) and `tests/shared/shared-files.test.ts` (sibling repositories not found above a worktree). Both fail the same way on the base `6c923bb` (baseline log: 3 failed suites, the third being the timing test `tests/docker/with-docker-slot.test.ts`, which passed in this run: flaky under load). The 3 skipped tests are the same 3 skipped on the base; none belongs to this change. `stubs`, `paths`, `ownership`, `scripts` pass.
- `npm run terminal:test` (Angular, Vitest): 53 files, 508 tests passed.
- Root `typecheck` (all workspaces, `apps/terminal` included): exit 0. `sync-core` lint: exit 0. Root `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:ownership`, `check:i18n`: exit 0. `check:shared-drift` exit 0 with the three sibling warnings "not found, skipped" (not a pass in the sense of the protocol; the lane gate runs it with absolute paths).
- `verify:fast` as a single chain does not reach its end in a worktree because of the 2 environment failures above; the steps were therefore run one by one, as listed. The full `verify` (needs `terminal:build`, Docker image and `test:db`) was not run: outside this lane, which starts no container.
- Runtime: `src/hint` about 6 s; `sync-core` unit about 2 minutes; root unit about 3 minutes.
- Notes: one defect found by the root typecheck and fixed in `55cbc50`: `apps/terminal` compiles the `sync-core` source with `noPropertyAccessFromIndexSignature`, and the validators read frame members through an index signature (41 errors, only in `validators.ts`); the members are now named. Mutation spot check (5.3), by hand, file restored after each, all killed: (1) pull trigger without the coalescing branch: `gives at most 2 pulls for a burst ...` and `never runs two pulls at once` fail; (2) constructor ignoring the budget result: `refuses a poll of 9 s in LAN mode ...` fails; (3) token appended to the socket URL: `opens with the token in the subprotocol and no query string in the url` fails; (4) LAN loop resetting the attempt on a non-200: `backs off 1,000 to 30,000 ms over 7 failures ...` and `treats a 401 that remains as a network failure ...` fail.

## Scenario map (task 5.2)
`reports/2026-12-22-scenario-test-map.md`. Open scenarios (feature, section 4): chip, service, providers, `fleet.config.error` text, the `appliedCursor()` adapter, `chained: false` in the event-log adapter, the real bundle grep of 4.8. The queue figures scenario (3 pending, 1 in flight, 4 at level 1, 2 quarantined gives depth 8 and 90 s) is computed by P14 and tested there (`client/__tests__/queue-status.test.ts`, test "gives the heartbeat example"); the builder test passes the figures through.

## Database State Verification
- Not applicable (tasks 6.1, 6.4, 6.5): this change creates no table and connects to no database (pure TypeScript over fake ports), and lane p18 starts no container (parallel run 2 rules). No `docker` or `with-docker-slot.sh` command was run; no baseline to compare.
- State restored: not applicable.

## Manual Endpoint Testing with curl (task 7.1): N/A with reason
This change adds no HTTP endpoint (it is a client). The fake LAN server and fake ingest of the P17 fixtures belong to lane L10 and are not in this worktree. The request shapes (`GET {lanBaseUrl}/k9/v1/hint?afterSeq=<n>&waitSeconds=25`, `POST {lanBaseUrl}/k9/v1/heartbeats`, `POST {ingestUrl}/k9/v1/heartbeats` with a bearer token, socket subprotocols `['k9.v1', 'bearer.<token>']`) are pinned by tests: `lan-hint-loop.test.ts` (request shape), `heartbeat-sender.test.ts` (routes, headers: no `Authorization` or proof on the LAN route; bearer on the ingest) and `cloud-socket-loop.test.ts` (URL without query).

## Spec edits and findings (CLAUDE.md section 7)
- `design.md` D1: paragraph "Build differences" added before the build (clock port, random port, reused P14 types, `forceRefresh`, async `appliedCursor()`, abort port, `EventLog` payload). Task 9.3 needs the orchestrator to confirm that it touches no frozen contract.
- `tasks.md`: notes next to 0.2, 0.3, 0.4 and 7.1.
- 0.4: the six rows of P17 D1 and D1a agree word for word; D1a adds a note on the Authentication row ("built by P04 `createLanFetch`, not here").
- P04 `DeviceAuth` has no forced renewal (`accessToken()` renews at its refresh time; `recoverLanAuth()` is LAN only): the section 4 adapter maps `forceRefresh` to `accessToken()`; on a cloud 401 the client holds 30 s after a second 401 (specified outcome).

## Outcome
- Step 6 status: PASS for the scope of this session (the tests of this change and of the touched packages pass; the 2 root failures are environment failures of the worktree that also fail on the base).
- Blocking issues: none. Left open on purpose: sections 4, 8, 9, 10.
