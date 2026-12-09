# Lane L2 brief: SQLite store and replica client (job 027e-wave1-L2-store-replica)

Repo: CC_SUIT_POS (agent cc-pos-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-L2/CC_SUIT_POS`, branch `factory/027-L2`, from the tag `027-wave-1-base` of the integration branch `factory/027-phase2-pos-and-signing`. Node 22. No Docker needed (SQLite in Node). First thing: `npm ci` in the worktree (keep node_modules out of git). Siblings read-only through `VENDOR_SIBLINGS_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-siblings`.

Changes, in this order:
| Session | Change | tasks.md sections (unchecked lines) |
|---|---|---|
| S1 | pos-terminal-local-store-sqlite (P02) | 0 to 4 (20) |
| S2 | P02 | 5 to 9 (23) |
| S3 | pos-sync-replica-client (P03) | 0 to 6 (33) |
| Gate | P02 sections 10 to 14, P03 sections 7 to 11 once; P02 section 15 and P03 section 12 are the orchestrator's |

Owned paths: `packages/store-sqlite/**` EXCEPT the till, identity (devices and operators), fiscal aggregates and their migration manifests, the migration range guard (`packages/store-sqlite/scripts/**`), `stub-fails/**` and the central `src/migrations/index.ts` (never edited); `packages/replica-client/**`; `apps/terminal/src/app/features/replica-status/**`. Check with `node scripts/check-lane-ownership.mjs L2 --base 027-wave-1-base`. To add a migration: create `NNN-name.ts` exporting `{ id, sql }` in your area folder and list it in your area manifest (`src/migrations/<area>/index.ts`); the runner imports only `src/migrations/index.ts`. The wiring file `src/adapter/repositories.ts` was created once by E4: replace only the `*.sqlite.ts` stub of YOUR aggregates (replica, sale, event log, upload queue); never edit the wiring file.

Frozen inputs (never edit): E4 `@cc-suit/store-ports` (conformance suite: every adapter must pass it) and `@cc-suit/device-ports`; `vendor/k4` (apply rule, hash) and `vendor/pos-domain`. Amendments already in the task text: A-3 (`appliedSeq` in `ReplicaCursorState`), A-8 (`HttpPort`), A-26 (queue retry semantics), A-9 (`wipe`).

Lane gate: root `npm run verify` green, store conformance suite green against SQLite, crash tests, ownership 0 outside. Report: `reports/lane-L2-gate.md`.
