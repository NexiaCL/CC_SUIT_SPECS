# Handoff par-p14: terminal sync-up client (`pos-terminal-sync-up`)

Worktree `.factory-worktrees/par/p14/CC_SUIT_POS`, branch `par/p14`, HEAD `15ca22f`, 9 commits over `par/base`, clean. Owned paths: `packages/sync-core/src/client/**`. Ownership check `L9`: 54 paths, 0 outside.

## Done
Sections 0 to 9 of `tasks.md` (ports and validators, backoff and transport, items and local checks, the drain loop, failure classes, version skew R-4, level 1 to 2 and purge, counter recovery and gaps, status, queue port, events, scheduling, and the verification suite with the kill sweep). Commits `23ab6ab`, `c030719`, `f2f296f`, `54ec3cb`, `661ef8f`, `7b6a824`, `973f577` (section 8), `f8e7af4` (section 9), `15ca22f` (two extra tests). One code change inside a `test:` commit: `startSyncUp` sets `state.noIdentity` before the first status.

## Verified (by the agent)
`SPEC_ROOT=/Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_SPECS jest --selectProjects unit` in `sync-core`: 64 suites, 822 tests, 0 failures (with `SPEC_ROOT` set the layer text is compared with section 6.10). Kill sweep: 69 port calls on the cloud receiver and 160 on the branch receiver, 0 failures; removing the answer transaction as a mutation fails 16 runs per role. `tsc` and the browser profile `tsc -p tsconfig.browser.json` exit 0; `eslint src` exit 0.

## Left to do
Section 10 (the `sync-status` screen in `apps/terminal/src/app/features/sync-status/**`, 8 lines): wait for the design rework of the terminal. Sections 11 to 16 (ceremony: review of tests, runs, curl N/A, Playwright, docs, lane gate). Section 0's `verify:fast` line stays open until the orchestrator fixes the two red base steps.

## Decisions and spec edits made (artifacts first)
Recorded in `reports/2026-12-22-p14-build-findings.md` and in `design.md` D13 and the verification spec: the receiver adapter answers in the order of the request (a reordered answer made the client refuse every batch and never progress); the support files of `__tests__` import nothing from `conformance/`, `pos-core` or `node:*` (E5 guard), so each test builds the receiver with `createInMemoryUnderTest`; the no-identity scenario states that the first status already reads the identity; the key length is 79 plus the digits of the sequence; the idle cadence allows the first mark check.

## Risks and notes
`REORDER_ITEMS` now proves only the receiver's handling of shuffled items, not the client. The privacy canary does not cover rendered DOM text or the `QuarantineView` (section 10). Sales arrive in waves in the sweep (4 waves of 5, because one batch of 20 gives 37 port calls, below the 40 of the spec).

## Resume
New agent on `par/p14`, range: section 10 once the design rework lands, then sections 11 to 16. Port to the app: `DEVICE_AUTH` and `HTTP_FETCH` tokens in `apps/terminal/src/app/features/enrolment/device-auth.token.ts`, `TerminalConfig.cloudSyncBaseUrl` (amendment A-27), `STATUS_SLOT` for the status component.
