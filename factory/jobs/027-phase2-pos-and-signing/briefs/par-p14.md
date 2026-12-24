# Lane par-p14: terminal sync-up client (P14, `pos-terminal-sync-up`)

Worktree `.../par/p14/CC_SUIT_POS`, branch `par/p14`. Owned paths (lane L9 of `ownership.json`): `packages/sync-core/src/client/**` (and its `__tests__`), `packages/sync-core/src/hint/**` is NOT in range. The terminal feature `apps/terminal/src/app/features/sync-status/**` is UI: out of range this session.

| Session | tasks.md sections of `openspec/changes/pos-terminal-sync-up` | Open lines |
|---|---|---|
| S1 | 0 to 9 (ports, backoff and transport, items, drain, failure classes, level 1 to 2, counter recovery and gaps, status and scheduling, the verification suite) | about 48 |
| later | 10 (the `sync-status` screen, after the design rework), 11 to 16 (ceremony) | not now |

Frozen inputs: E5 `pos-sync-upload-contract` (`packages/sync-core` contract and conformance suite, in-memory server), E4 `store-ports`, P01 `pos-core` sale domain, P02 SQLite store. Defaults for OQ-P14-1 to OQ-P14-6 are in `design.md`; take them without asking. The browser profile `tsconfig.browser.json` must compile `src/client`.

Done when: sections 0 to 9 ticked, `npm run test:unit --workspace @cc-suit/sync-core` green, conformance suite green against the client, typecheck and lint of the package clean, `node scripts/check-lane-ownership.mjs L9 --base par/base` shows nothing outside the owned paths that is yours.
