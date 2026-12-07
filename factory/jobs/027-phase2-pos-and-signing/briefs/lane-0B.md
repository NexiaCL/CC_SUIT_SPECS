# Lane 0B brief: MFL skeleton, fiscal port, admin API contracts (job 027b-wave0-mfl-contracts)

Repo: CC_SUIT_MFL (agent cc-mfl-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027b-wave0-mfl-contracts/CC_SUIT_MFL`, branch `factory/027b-wave0-mfl-contracts`. `COMPOSE_PROJECT_NAME=027b-mfl`. Ports: Postgres 55436, PgBouncer 56436, fiscal-config 3400, local instance 3401, cloud instance 3402, outbox 3403, console 4204 (`lsof -i :<port>` first; bind 127.0.0.1). Node 22. The repo holds only the initial README. This repo holds no POS code and the POS repo must not depend on the signing library.

Changes in this order (E7 needs E6, E7b needs E7):
| Session | Change | tasks.md sections |
|---|---|---|
| S1 | pos-mfl-scaffold (E6) | 0 to 3 (25) |
| S2 | E6 | 4 to 5 (29) |
| S3 | E6 | 6 to 8 (19) |
| S4 | E6 | 9 to 12 (34) |
| S5 | pos-mfl-fiscal-port (E7) | 0 to 5 (35) |
| S6 | E7 | 6 to 8 (28) |
| S7 | E7 | 9 to 12 (22; section 12 vendoring and freeze, do not tag) |
| S8 | pos-mfl-admin-api-contracts (E7b) | 0 to 3 (24) |
| S9 | E7b | 4 to 6 (28) |
| S10 | E7b | 7 (11) |
| Gate | all three | ceremony sections of E6 (13-17), E7 (13-17), E7b (8-12) once |
E6 section 18, E7 section 18 (release, tag `fiscal-port-v1.0.0`, copy commit) and E7b section 13 are the orchestrator's. The `1.0.0` tag is cut only after E7b is merged, never at the end of E7 (s1-review item 6; a release-gate test enforces it).

Owned paths: root (not `vendor/**`), `packages/fiscal-port/**` (incl. `terminal-api/terminal-api.v1.json`, written by `scripts/extract-terminal-api.mjs`), `packages/test-signer/**`, `packages/mfl-core/src/ports/**`, `services/*/openapi/**`, all stubs and extension folders, `web/` shell, `scripts/**`.

Frozen inputs: shared set from `../CC_SUIT_MAESTRA/test-support/` (same drift check as lane 0A); K1/K2 fixture copies come later by orchestrator copy commit (A-20). No signing library is extracted here (that is M01).

Lane gate: `npm run verify` green; `SigningStore` conformance green on the fake; E7 conformance green on the test signer; OpenAPI files lint clean; drift check exits 0. Curl: E6 builds the local instance health endpoint and E7 the test-signer HTTP handler: curl both once. Report: `reports/lane-0B-gate.md`.
