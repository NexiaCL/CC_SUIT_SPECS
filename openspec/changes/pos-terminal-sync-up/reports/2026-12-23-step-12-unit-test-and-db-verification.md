# Step 12 Report - Unit Tests and Database Verification (ceremony session, lane par4-c14)

- Date: 2026-12-23
- Change: pos-terminal-sync-up (P14)
- Agent: cc-pos-agent (Sonnet), worktree `.factory-worktrees/par/c14/CC_SUIT_POS`, branch `par/c14`, base `824b20e` (POS `qa`), commits of this session `47f7de0` (client README) and `f3dad33` (test for a gap number with no local row, found missing by the scenario map). Node 22.22.3.
- Scope: the open lines that are not screens (0.2, 11.x, 12.x, 13.1, 14.x, 15.x, 16.x). The terminal screens (section 10) wait for the design rework; no Docker was started (lane c20 owns the one database).

## Commands Executed
Each step of `verify:fast` was run one by one (the chain cannot end in a worktree: two root suites fail on the base). Logs outside the checkout in the lane scratch folder.

| Step | Result | Time |
|---|---|---|
| `scripts/check-node-major.mjs` | exit 0 | 0 s |
| `npm run typecheck` (root and every workspace, `apps/terminal` included) | exit 0 | 125 s |
| `npm run lint` | exit 0 | 168 s |
| `npm run check:secrets` | exit 0 | 107 s |
| `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps` | exit 0 each | 0, 4, 17, 0 s |
| `check:shared-drift` | exit 0 with 3 warnings "sibling ../CC_SUIT_ADMIN, MAESTRA, TENANT_ADMIN not found, skipped" (not a pass in the sense of the protocol) | 1 s |
| `check:ownership`, `check:i18n` | exit 0 | 12 s, 1 s |
| `npx jest --selectProjects unit --maxWorkers=2` in `packages/sync-core` | exit 0 | 128 s |
| `npm run terminal:test` | exit 0 | 79 s |
| `npx jest --selectProjects unit --maxWorkers=2` at the root (E3 skeleton suites `workspaces`, `scripts`, `stubs`, `paths`, `ownership` included) | exit 1 (2 known failures, below) | 428 s |
| `npx tsc --noEmit -p packages/sync-core/tsconfig.browser.json` (9.8, rerun) | exit 0 | |
| `node scripts/check-lane-ownership.mjs L9 --base 824b20e` | `2 paths checked, 0 outside`, exit 0 | |

## Unit Test Results
- `@cc-suit/sync-core` unit (contract, client, conformance, hint): 79 suites, 1,066 tests passed, 0 failed, 0 skipped. After the README commit, `src/client`, `src/hint` and `src/contract` again: 59 suites, 721 tests passed (a first run of `src/client` failed one guard: my README named the test adapter file and the E5 guard `is not part of the package barrel or the production sources` forbids that text under `src`; reworded, green).
- Terminal (Angular, Vitest): 53 files, 508 tests passed.
- Root unit project: 55 suites, 53 passed, 2 failed; 638 tests passed, 2 failed, 3 skipped (the same 3 skipped on the base). The 2 failures are the known drift of the base and not of this change: `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` (the sibling repositories do not exist next to a worktree). `stubs`, `paths`, `ownership` and `scripts` pass; no stub test is outdated by this change (11.1). The timing test `with-docker-slot` passed in this run. `store-sqlite` `migrate-kill` was not run (this change does not touch `store-sqlite`).
- Chaos seeds (task 12.6): 20 of 20 for the cloud receiver (each ends with 200 items, mark 200, no alert, every entry acknowledged; seed 1 shows `DROP_REQUEST`, `DROP_RESPONSE`, `DUPLICATE_REQUEST`, `REORDER_ITEMS`), 20 of 20 for the branch receiver (200 items at the branch and at the cloud, equal bodies, all at level 2); same seed gives the same run; two clients by mistake leave 200 items.
- Kill sweep: 69 port calls in the dry run for 20 sales against a cloud receiver (69 runs, 20 kills inside the answer transaction, 0 failures) and 160 against a branch receiver (160 runs, 60 kills inside the answer transaction, 0 failures). Measured again in this session (`--verbose`), not copied.
- 200 offline sales: 40 failed cycles with 200 entries untouched, then 200 items uploaded in 2 requests of 100, mark 200, 0 open gaps, 0 alerts, queue `{pending 0, inFlight 0, awaitingCloud 0, quarantined 0, acknowledged 200}`, hand replay of the 2 requests under new batch ids gives 200 `ALREADY_KNOWN` and still 200 stored.
- New test of this session: `lost-sequence.test.ts` (1 test, passes; lint, `tsc` and the browser-profile compile exit 0); `src/client` and `src/contract` after it: 45 suites, 478 tests passed.
- Verification suite (5 files, `--verbose`): 48 tests passed in 25.9 s.

## Mutation spot check (task 11.3), by hand, file restored after each, `git diff --stat` empty after the five
| # | Rule changed | File | Result |
|---|---|---|---|
| 1 | acknowledge without checking the key (the key comparison of `checkUploadAnswers` removed) | `drain.ts` | killed: 3 failed in `drain.test.ts` and `failures.test.ts` (`refuses an answer with another key`, `refuses answers in another order`, `swapped answers change no entry and the resend is safe`) |
| 2 | apply answers outside one transaction (`applyActions` over `store.repositories`) | `apply.ts` | killed: `applies nothing when the store fails at the 40th write of 100 answers, then resends and gets 100 already-known` (the kill sweep killed it in the first build as well, 16 runs of each role) |
| 3 | claim while `updateRequired` (the return after a failed mark probe removed) | `sync-up.ts` | killed: 3 failed (`while held, the only traffic is a probe to route 3 ...`, `selling continues: ... no upload is sent`, `a 426 that excludes version 1 keeps the state ...`) |
| 4 | skip the mark check (`counterChecked` never false) | `sync-up.ts` | killed: 14 failed in `counter.test.ts` |
| 5 | quarantine on a whole-request failure (`scheduleRetry` replaced by `quarantine` in `failUpload`) | `drain.ts` | killed: 7 failed (`503 on the first attempt ... nothing quarantined`, `a request that does not answer within 30,000 ms ...`, the three `401` tests ...) |

## Database State Verification
- 12.1, 12.3, 12.4, 12.5: not run, with the reason of the brief: no table is created by this change and no Docker was started in this lane; the orchestrator runs the root `test:db` at integration. The unit tests of this change use no database. Nothing to restore; `docker ps` was not used.

## Outcome
- Step 12 status: PASS for the targeted scope (12.2 and 12.6). 12.1 and 12.3 to 12.5 stay open for the integration run; `verify:fast` (0.2, 16.2) stays unticked: its unit step has the 2 known red suites of the base.
- Blocking issues: none for this change.
