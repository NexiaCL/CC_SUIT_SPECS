# Lane par2-p25: terminal failover client (P25, `pos-terminal-failover-client`), no database

Worktree `.../par/p25/CC_SUIT_POS`, branch `par/p25`. Ownership lane `L15` (the paths of P24, P25, P19 in `ownership.json`; P24 already merged, do not edit its files except to import).

| Session | tasks.md sections | Note |
|---|---|---|
| S1 (now) | 0 to 4 (order, candidates, stickiness and level; in-doubt resolution; device registration and lease; fault matrix: pure code with fakes and fault injection in process), 6 (review of existing unit tests), 7 (run tests) | pure code only |
| open on purpose | 5 (wiring in `supervisor.providers.ts` and the gate input) | terminal UI waits for the design rework: leave unticked and say so |
| later | 8 to 11 | not now |

Frozen inputs: the fiscal client of P24 (`packages/fiscal-client`, in the base; fake the fiscal API from the vendored port), `FISCAL_POLICY` (declared by P10 in `apps/terminal/src/app/features/tender/tender.tokens.ts`; read it, do not edit it). If the change needs a path outside `L15`, stop and report it instead of widening the lane.

Done when: sections 0 to 4, 6 and 7 ticked, unit green, typecheck and lint of the touched packages clean, ownership check `L15`.
