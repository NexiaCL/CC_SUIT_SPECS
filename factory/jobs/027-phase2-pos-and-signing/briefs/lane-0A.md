# Lane 0A brief: POS skeleton and contracts (job 027a-wave0-pos-skeleton)

Repo: CC_SUIT_POS (agent cc-pos-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027a-wave0-pos-skeleton/CC_SUIT_POS`, branch `factory/027a-wave0-pos-skeleton`. `COMPOSE_PROJECT_NAME=027a-pos`. Ports: Postgres 55435, PgBouncer 56435, terminal 4203, sync 3300, gateway 3301, reporting 3302, branch server 3303 (`lsof -i :<port>` first; all bind 127.0.0.1). Node 22 (build-common.md). The repo holds only the initial README.

Changes, strictly in this order (E5 imports E4 types). Paths: `openspec/changes/<change>/` in the specs workspace.
| Session | Change | tasks.md sections (unchecked lines) |
|---|---|---|
| S1 | pos-terminal-scaffold (E3) | 0 to 3 (26) |
| S2 | E3 | 4 to 7 (40) |
| S3 | E3 | 8 to 11 (35; section 9 is the Ionic spike: record result and fallback in `design.md`) |
| S4 | pos-terminal-store-contract (E4) | 0 to 4 (33) |
| S5 | E4 | 5 to 12 (23) |
| S6 | E4 | 13 to 16 (16) |
| S7 | pos-sync-upload-contract (E5) | 0 to 3 (28) |
| S8 | E5 | 4 to 9 (28) |
| S9 | E5 | 10 to 12 (14) |
| Gate | all three | ceremony sections of E3 (12-16), E4 (17-21), E5 (13-17), once, then the lane's own gate checks below |
Sections "Phase A gate" (E3 17, E4 22, E5 18) belong to the orchestrator.

Owned paths (everything else is read-only): root files, `apps/terminal/**`, all package and service stubs, `vendor/**`, `scripts/**`, `.githooks/**`, `docs/**`, `contracts/sync-v1/**`, `packages/store-ports/**`, `packages/device-ports/**`, `packages/sync-core/{conformance,src/contract}/**`, `ownership.json` (E3 names the file; plan said `lanes.json`).

Frozen inputs (read-only siblings on `main`): `../CC_SUIT_MAESTRA` (shared set in `test-support/` with `SHARED_MANIFEST.sha256`, `scripts/check-shared-drift.sh`, `contracts/k4`), `../CC_SUIT_TENANT_ADMIN/contracts/k9`. `vendor/fiscal-port` and `vendor/k2` arrive later by orchestrator copy commits; the skeleton only creates folders, manifest and drift entries (amendment A-20).

Lane gate (all must hold): `npm run verify` green; Ionic spike recorded; E4 repository conformance green on the in-memory fakes; E5 conformance green on the in-memory server; `check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` exits 0; `check-lane-ownership` passes. Report: `reports/lane-0A-gate.md`.
