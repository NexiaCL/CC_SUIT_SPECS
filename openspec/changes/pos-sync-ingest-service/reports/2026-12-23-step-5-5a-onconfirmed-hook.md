# Step 5.5a Report - onConfirmed hook of the confirmation route (P12, lane L5)

- Date: 2026-12-23
- Change: pos-sync-ingest-service, task 5.5a (finding F-10 of `pos-branch-server-sync-relay`)
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c16/CC_SUIT_POS`, branch `par/c16`, base `7995f90`
- Commits: `4e31f24` (feat), `4d2ba76` (README)

## What changed

- `packages/sync-store-pg/src/receiver/ports.ts`: `ConfirmedGap`, `OnConfirmed`, and the optional `onConfirmed` of `PgReceiverDeps`. Exports are additive (the index re-exports `ports`).
- `packages/sync-store-pg/src/receiver/receiver.ts`: in `confirmGaps` the `RECORDED` confirmations are collected; after `saveTerminal` (gap rows written) the hook runs once per recorded confirmation with the same `tx`. `NOT_A_GAP` and `ALREADY_RESOLVED` never reach it. A throw is caught by `transact`: rollback and 503 `UNAVAILABLE`.
- `packages/sync-store-pg/src/receiver/extensions.db.test.ts`: two tests, written before the code. Red run: 2 failed, 8 passed (the hook was never called; a throwing hook still answered 200).

## Commands and results (Docker project `par-c16`, node 22.22.3)

| Command (from `packages/sync-store-pg`) | Result |
|---|---|
| `npx jest src/receiver/extensions.db.test.ts --selectProjects db --runInBand` (before the code) | 2 failed, 8 passed |
| `npx jest src/receiver --selectProjects db --runInBand` | 6 suites, 114 of 114 passed |
| `npx jest src/receiver/pg-cloud.conformance.db.test.ts --selectProjects db --runInBand` | 89 of 89 passed |
| `npx jest src --selectProjects unit --maxWorkers=2` | 7 suites, 58 of 58 passed |
| `npx tsc --noEmit -p tsconfig.json`, `npx eslint src` | no output |

## Scenarios

- "Hook sees only a new confirmation": one call `{terminalId: T1, sequence: 2, resolution: 'CANCELLED'}`; the resend answers `ALREADY_RESOLVED` and the confirmation of sequence 1 answers `NOT_A_GAP`, neither calls the hook; inside the hook the same `tx` counts 0 `OPEN` gap rows (the update is visible there).
- "Confirmation hook failure rolls back": the first request answers 503, `getHighWaterMark` shows `openGapCount` 1; with a working hook the retry answers `RECORDED` and the hook is called once.

Design choice: with several confirmations in one request the hook runs once per recorded one, after all gap rows are written (not inside the loop), so a hook that reads `sync_gap` sees the final state of the request.
