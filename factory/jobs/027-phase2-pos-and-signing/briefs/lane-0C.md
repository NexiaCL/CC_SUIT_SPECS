# Lane 0C brief: Phase 1 close-out and device credential (job 027c-wave0-platform-identity)

Repos: CC_SUIT_ADMIN (cc-admin-agent), CC_SUIT_TENANT_ADMIN (cc-tenant-admin-agent), CC_SUIT_MAESTRA (cc-maestra-agent). One repo at a time (Docker 6 GB, two JVMs at once is the memory spike). Worktrees under `.factory-worktrees/027c-wave0-platform-identity/<RepoDir>`, branch `factory/027c-wave0-platform-identity` in each repo. `COMPOSE_PROJECT_NAME=027c-<repo>`; use each repo's configured ports (in use: 55432-55434, 56432-56434, 3100, 3200, 3209, 4201, 4202). Node 22. Database lane: it takes a Docker slot (`scripts/with-docker-slot.sh` if present).

Order: E0 then E1 (E2 is tier C, not here).
| Session | Change | tasks.md sections |
|---|---|---|
| S1 | pos-phase1-closeout (E0) | all build sections 0 to 4 (24) |
| S2 | pos-device-credential-k2-extension (E1), ADMIN | A0 to A3 (23); A1 released as `k2-device-v1.0.0` |
| S3 | E1, ADMIN | A4 to A6 (16) |
| S4 | E1, TENANT_ADMIN and MAESTRA | T0 to T5 and M0 to M3 (30), after A1 merged |
| Gate | E0, E1 | ceremony: E0 sections 5 to 9, E1 A7-A11, T6-T10, M4-M8, then X0 (6, cross-repo record) once per repo |

Owned paths: E0 `web/scripts/check-core-drift.mjs` and `web/README.md` of ADMIN and TENANT_ADMIN plus the bookkeeping files in the specs workspace; E1 ADMIN `contracts/k2/**`, `src/issuer/device-credentials.ts`, `src/handlers/**`, `serverless.yml` (new routes), `db/changelog/**` (new changesets `device_credential`, `device_proof_seen`); TENANT_ADMIN `src/adapters/dev-credential-issuer.ts`, `dev-device-credential.ts`, `src/fleet/ingest.ts`, `src/terminals/enrolment/exchange.ts` and tests; MAESTRA `src/auth/token-verifier.ts` and tests.

This lane builds real HTTP routes: curl them at the gate (ADMIN issue, revoke, exchange; TENANT_ADMIN enrolment answer; MAESTRA verifier). Security-sensitive: run this lane's builder on Opus for A4 to A6 (tokens, proof, replay).

Lane gate: `verify` green in the three repos with siblings side by side; `k2-device-v1.0.0` released. Report: `reports/lane-0C-gate.md`.
