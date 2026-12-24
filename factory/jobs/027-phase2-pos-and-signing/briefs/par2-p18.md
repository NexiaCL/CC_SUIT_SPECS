# Lane par2-p18: terminal hint and heartbeat client (P18, `pos-terminal-hint-heartbeat-client`), no database

Worktree `.../par/p18/CC_SUIT_POS`, branch `par/p18`. Ownership lane `L9`: `packages/sync-core/src/{client,hint}/**`, `packages/pos-core/src/operators/**`, the terminal features of the lane, and the `jsonKeys` of the lane.

| Session | tasks.md sections | Note |
|---|---|---|
| S1 (now) | 0 to 3 (timing and validators, hint reaction, heartbeat: pure code with its tests first), 5 (review of existing unit tests), 6 (run tests) | pure code only |
| open on purpose | 4 (Angular feature) and its status slot, 8 (E2E, wave 6) | wait for the design rework of the terminal: leave them unticked and say so |
| later | 9, 10 | not now |

Frozen inputs: the sync-up client of P14 (`packages/sync-core/src/client/**`, already in the base) and the K9 simulator; the status bar slot token `STATUS_SLOT` is not edited. Section 7 (curl) is "N/A with reason": write the reason where the task says so.

Done when: sections 0 to 3, 5 and 6 ticked, `sync-core` unit green, typecheck and lint of the touched packages clean, ownership check `L9`.
