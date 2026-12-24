# Handoff par2-p18: terminal hint and heartbeat client (`pos-terminal-hint-heartbeat-client`, P18), pure-code session

Worktree `.factory-worktrees/par/p18/CC_SUIT_POS`, branch `par/p18`, base `6c923bb`, 4 commits (`7cab080`, `315697b`, `cd9700b`, `55cbc50`), clean. Owned paths written: `packages/sync-core/src/hint/**` only. Ownership check `L9 --base 6c923bb`: 43 paths, 0 outside (re-run at the end of the session, see the report).

## Done
Sections 0 to 3 (client core in `packages/sync-core/src/hint/`): validators without Ajv, budget input over the shared `propagationBudget`, backoff clamp over `fullJitterDelayMs`, LAN long-poll loop, own socket loop (rotation, silence, 3-failure stop), single-flight pull trigger, hint reaction (mode by `hasLanServer`), heartbeat builder, scheduler, sender (LAN, ingest, socket), connectivity state and tracker, `CONNECTIVITY_CHANGED` recorder, outage memory, clock offset, poll scheduler and `createHintHeartbeatClient(deps)` with `start`, `stop`, `snapshot`, `onChange`, `counters`. Section 5 (5.1 to 5.3) and section 6 (6.1, 6.4, 6.5 N/A with reason; 6.2, 6.3 run; 6.6 report). 7.1 N/A with reason. Reports: `openspec/changes/pos-terminal-hint-heartbeat-client/reports/2026-12-22-step-6-unit-test-and-db-verification.md` and `2026-12-22-scenario-test-map.md`.

## Verified (by the agent)
See the step-6 report for the one-line summaries: `src/hint` 244 tests, `sync-core` unit 79 suites 1,066 tests 0 failed 0 skipped, root typecheck exit 0 (terminal included), `sync-core` lint exit 0, root lint and the checks up to `check:i18n` green, four hand mutations killed. `verify:fast` fails on the base too in a worktree: 3 environment failures (see the report).

## Left to do (open on purpose)
- Section 4 (Angular feature) and its status slot, 4.8 (terminal build, the real bundle grep: the pure function and its fixtures are in `__tests__/bundle-rules.test-support.ts`), section 8 (E2E, wave 6): wait for the terminal design rework. The feature must provide the adapters of the ports: `LanFetch` = `createLanFetch({ deviceAuth, baseFetch })`; `CloudFetch` (bare); `CloudSocketFactory` over `WebSocket` (subprotocols passed, URL never edited); `AccessTokens` over `DeviceAuth.accessToken()` (see risks); `FeedPuller.appliedCursor()` over `ReplicaRepository.getCursorState().appliedSeq` (null for a null state); `EventLog.append` adding `chained: false`; `NodeIdentity` from `DeviceCredentialRecord` plus `TerminalConfig` (A-27); a `RandomPort` through `createRandomPort(SecureRandomPort)`; `abort: () => AbortHandle` over `AbortController`.
- Sections 9 and 10 (README of `src/hint`, docs, lane gate) are scheduled for a later session.

## Risks and notes
- Spec edit made first (CLAUDE.md section 7): `design.md` D1, paragraph "Build differences" (clock port, random port, reused P14 types, `forceRefresh`, async `appliedCursor()`, abort port, `EventLog` payload). Task 9.3 asks the orchestrator to confirm it touches no frozen contract.
- P04 `DeviceAuth` has no forced token renewal: the adapter of `forceRefresh` can only call `accessToken()`. On a cloud 401 the client then retries with the same token, gets a second 401 and holds 30 s (the specified result), so a revoked token is handled; a token that expired early is renewed by P04 at its own refresh time.
- The first heartbeat in direct mode leaves at t=0 before the socket is open, so it goes by HTTP to the ingest (the spec rule for "no socket open"). Flagged in the 120 s test.
- A token already near its end rotates the socket after 10 s at the earliest (`shortcut` comment in `cloud-socket-loop.ts`): upgrade if tokens ever live under 70 s.
- A hint that does not move the cursor (not newer, other store, or a failing pull) makes the LAN loop wait the connection backoff instead of looping at once, so it cannot spin; the spec only lists the 204 as an immediate loop.
- `terminal` compiles `sync-core` source with `noPropertyAccessFromIndexSignature`: validators read frame members by name (fixed in `55cbc50`); the root `typecheck` is the guard.
- Pure helpers (validators, ports, backoff clamp, budget input) were written together with their tests, not strictly test first; the four mutation checks of 5.3 and the Ajv agreement test cover them.

## Resume
After the design rework: a new agent for section 4 (providers start once after the identity and stop on revocation, adapters, `connectivity.service.ts`, the chip in `STATUS_SLOT`, the 10 `fleet.*` i18n keys, `fleet.config.error` on `POLL_BUDGET_EXCEEDED`), then 4.8, 8 (wave 6), 9 and 10. Start with `grep -n '^- \[ \]' tasks.md`.
