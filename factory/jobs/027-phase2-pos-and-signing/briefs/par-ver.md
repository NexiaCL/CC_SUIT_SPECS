# Lane par-ver: verification and documentation of what is already built (no database)

Worktree `.../par/ver/CC_SUIT_POS`, branch `par/ver`. Writes only: `packages/store-sqlite/docs/adapter.md`, `packages/replica-client/docs/replica-client.md`, `packages/pos-core/conformance/sale/README.md`, `apps/terminal/src/app/features/replica-status/README.md`, and tests that the scenario map shows missing. No production code unless a test finds a defect (then artifacts first, one commit per defect).

Changes and sections, in this order (all under `../CC_SUIT_SPECS/openspec/changes/<change>/tasks.md`):
1. `pos-terminal-local-store-sqlite` sections 10 to 14 (section 15 is the orchestrator's).
2. `pos-sync-replica-client` sections 7 to 11 (section 12 is the orchestrator's).
3. `pos-terminal-sale-domain` sections 9 to 13 (section 14 is the orchestrator's).
4. `pos-terminal-checkout-ui` 5.5, 7.2, 8.1, 8.3, 8.4, 8.7 and `pos-terminal-tender-and-receipts` 6.3, 7.2, 9.1 to 9.8, where they only need the SQLite adapter or test runs.

For each: the scenario to test map (table in the report), a hand mutation check on the rules the change adds, the targeted runs (`npm run test:unit --workspace <ws>`, `test:conformance`, `test:crash` for the store, `npm run terminal:test`), state equal to baseline, the report from the template of `docs/openspec-tasks-mandatory-steps.md` in the change's `reports/` folder. The N/A sections (no endpoint, no screen) are recorded as N/A with the reason. Known failure on the base: `store-sqlite/tests/crash/migrate-kill.test.ts` and `pos-core/src/identity/lan-surface.test.ts` (generated android asset): report them, do not hide them, do not fix them in this lane.
