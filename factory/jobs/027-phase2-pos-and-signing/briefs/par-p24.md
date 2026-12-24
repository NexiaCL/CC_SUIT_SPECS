# Lane par-p24: fiscal journal client (P24, `pos-terminal-signing-journal-client`)

Worktree `.../par/p24/CC_SUIT_POS`, branch `par/p24`. Owned paths (lane L15): `packages/fiscal-client/**`, `packages/store-sqlite/src/repositories/fiscal-journal.sqlite.ts`, `packages/store-sqlite/src/migrations/fiscal/**`. The terminal screens (`reports`, `supervisor`) are not in this change.

| Session | tasks.md sections of `openspec/changes/pos-terminal-signing-journal-client` | Open lines |
|---|---|---|
| S1 | 0 to 6 (client core, probe and readiness, SQLite journal, recovery and reconcile, no key on the terminal, mutation checks) | about 25 |
| later | 7 to 12 (ceremony) | not now |

Frozen inputs: `vendor/fiscal-port` (port v1, `createHttpFiscalPort`, `assertFiscalGrade`, the error catalogue, the test signer), E4 `store-ports` and `device-ports` (`HttpPort`), P01 `FiscalGateway`. The terminal holds no certificate, no CAF and no signing library (the static check of section 5 enforces it). Defaults of OQ-P24-1 to OQ-P24-7 in `design.md`.

Done when: sections 0 to 6 ticked, unit and conformance tests of `fiscal-client` and the fiscal journal green on SQLite, typecheck and lint clean, ownership check with `L15`.
