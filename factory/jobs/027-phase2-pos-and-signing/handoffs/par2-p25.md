# Handoff par2-p25: terminal failover client (`pos-terminal-failover-client`)

Worktree `.factory-worktrees/par/p25/CC_SUIT_POS`, branch `par/p25`, HEAD `43c738f`, 7 commits over `6c923bb`, clean. Owned paths: lane `L15` (only `packages/fiscal-client/**` was written). Ownership check `L15 --base 6c923bb`: 25 paths, 0 outside.

## Done
Sections 1.1 to 1.4, 2.1 to 2.5, 3.1, 3.2, 4.1 to 4.5, 6 and 7 of `tasks.md` (and 0.1, 0.3). Code in `packages/fiscal-client/src/`: `order.ts` (kind order, candidates, stickiness), `failover.ts` (`createFailoverGateway`: sign loop, level, probes, counters, `NOT_REGISTERED` flags), `resolution.ts` (multi-instance consult, `resolveElsewhere`, synthetic responses), `counters.ts`, `failover-types.ts`, `registration.ts` (register with a local-kind instance, renewal, expiry, revoke), plus additive edits to P24: `FiscalClient.consultOnce`, `JournalEvent.type` widened, the barrel. Commits `f97283b` (gateway), `ab36993` (in-doubt tests), `50e8f38` (registration), `3c0a582` (matrix harness, shim, S1 to S12), `88b2188` (property run), `730dcc8` (one more test), `43c738f` (registration error mapping after review: `VALIDATION_FAILED` reads as an invalid code, other 4xx are definite refusals, a renewal `404` flags the target).

## Verified (by the agent)
`npm run test:unit --workspace @cc-suit/fiscal-client`: 28 suites, 290 tests, 0 failed, 0 skipped, 107 s. `npm run terminal:test`: 53 files, 508 tests passed (no terminal file changed). `tsc --noEmit` and `eslint src` of the package exit 0. Property run: 500 scripts x 20 sales = 10,000 sales over P10 `requestDocument`, seed 20261204, 5 properties, 0 violations, 1,051 pair sales, about 100 s; the no-consult mutant fails it. Ten hand mutations each fail the suite (table in `reports/2026-12-22-step-7-unit-test-and-state-verification.md`). `npm run verify:fast`: every step passes up to `test:unit`, which is red only for `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` (no sibling repositories beside a worktree; same at the base).

## Left to do
- Section 5 (wiring): 5.1 `supervisor.providers.ts` provides `createFailoverGateway` when more than one target is configured (the targets, `createLanFetch({ recoverOn401: false })` per local instance, `fetchCentral` from the cloud client, `recordEvent` over `recordUploadedEventIn` with `deterministicEventId('SIGNING_JOURNAL', discriminator)`, and a loop calling `gateway.probeAll()` every 10 s and `registration.renewDue()`; `registration.onFlag` = `gateway.setNotRegistered`); 5.2 build and bundle check; 5.3 hand mutations (already done on the code in 6.3).
- 1.5 the status slot Vitest test; 1.6 the `recordEvent` wiring; 3.3 the `supervisor/register` screen and its strings (keys `supervisor.*`, then `npm run check:i18n`).
- 0.2 stays open (the base is red for two worktree-only tests). Sections 8 to 11 (curl N/A, Playwright list, docs `packages/fiscal-client/docs/failover.md` and the supervisor README, the lane gate).

## Decisions and spec edits made (artifacts first)
Ten findings in `reports/2026-12-22-p25-build-findings.md`, each already written into `design.md`, a `spec.md` or `tasks.md`: hyphenated registration code (`ABCD-1234-EFGH`, the vendored pattern), `SIGN_RESENT_IN_DOUBT` only when `inDoubt` was true, `consultOnce`, pair detection only when the first instance did not answer `signed`, `FETCHED_PORT_VERSION`, `terminalId` in the registration summary, sticky set by a probe and a 30 s skip after a failed call, matrix under `src/tests/matrix/`, a fifth property, S10 on the sale before its first tender.

## Risks and notes
- Same seed, same result: the 500-script digests (10,000 lines) of three further runs (alone, alone in a fresh process, inside the workspace command) are byte-identical and give 1,051 pair sales; one earlier run inside the workspace command gave 1,052 and was never reproduced (cause unknown, properties held). Do not call the scenario fully proven until it is seen again or explained.
- Edits of P24's files (outside the brief's frozen-input rule, listed in `reports/2026-12-22-p25-build-findings.md`): `FiscalClient.consultOnce` in `client.ts` and `types.ts` (needed by D4), `JournalEvent.type` widened in `journal-entry.ts` (could be a local union), the barrel. No P24 test changed.
- The property run takes about 100 s of the package unit run.
- The gateway has no timer of its own: the app must call `probeAll()` (every 10 s) and `renewDue()`; without probes the level reads `BLOCKED` and sticky never clears.
- `markInDoubt` failures (pinned by the test of `730dcc8`) and `recordEvent` failures are swallowed on purpose (a signed answer is never lost); the flag then lives in memory (suspect set) until a restart.
- The registration module never signs or hashes: P04's fetch builds the proof. The proof shape was only tested with a fake `deviceAuth`; P23 runs it for real.

## Resume
New agent on `par/p25`: read this file and `tasks.md` unchecked lines (`grep -n '^- \[ \]'`). The terminal UI items wait for the design rework; start with 5.1 when the providers file is stable.
