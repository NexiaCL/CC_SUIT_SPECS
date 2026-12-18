# Step T7 Report - Unit Tests and Database Verification (CC_SUIT_TENANT_ADMIN)

Date: 2026-12-17. Node 22.22.3 (the shell default is 18.16: the Node 22 bin goes first in `PATH`). Worktree
`.factory-worktrees/e1-k2-device/CC_SUIT_TENANT_ADMIN`, branch `feature/tenantadmin-device-credential-k2`, on top of
`ebd1d8f` (`origin/qa`, the deployed line, backend in `backend/`). Local PostgreSQL 55434 (PgBouncer 56434), database
`cc_tenant_admin`, project `tadmin-feature-tenantadmin-device-credential-k2`.

## Baseline before the tests (T7.1)

`npm run db:reset` first, then a one-off script (not committed) counted the rows of every public table and listed the roles.

| Item | Value |
|---|---|
| `databasechangelog` | 24 rows (no changeset was added by this change, as expected) |
| `databasechangeloglock` | 1 |
| Every other table (`store`, `terminal`, `tenant_ref`, `enrolment_attempt`, the event, audit and fleet tables) | 0 rows |
| Roles | `tadmin_app`, `tadmin_enrol`, `tadmin_migrator`, `tadmin_relay` |

## Results

| Check | Result |
|---|---|
| Static checks of `verify` (node major, typecheck, lint, secret scan, changelog, frontend isolation, shared drift) | all ok. The shared drift check skips the siblings that are not next to the worktree, so it compares the own manifest only |
| Targeted unit tests (T7.2) | the K2 verifier, the adapter, the stand-in, the configuration and the adapter set are inside the unit project |
| Targeted database tests (T7.2) | `src/terminals`, `src/fleet`, `src/app` pass |
| `npm run verify` (T7.3) | **exit 0 in 358 s**. Unit: 134 suites passed (2 skipped), **1,775 tests passed**, 39 skipped (the same skips as before the change). Database: **83 suites, 903 tests passed** |
| Flaky tests | none in two full database runs |

An earlier unit run on the worktree of the old layout (`027c`, before the move to the deployed line) had 4 failures in
`src/handlers/package-content.test.ts` with a clean tree: the zip of a previous `serverless package` was stale. It was
rebuilt with `npm run build && npx serverless package --stage local` and the test passed. This is not part of the new worktree.

## State after the tests (T7.4)

The same script after `npm run verify`: **identical to the baseline** (changelog 24, every table 0 rows, the same four
roles). No `db:reset` was needed after the final run.

## Mutation spot checks (by hand, the file restored each time)

| Mutation | Suite | Result |
|---|---|---|
| `KeySetTokenVerifier.verify` without the refusal of `node_type` | `k2-device-credential-verifier.test.ts`, `k2-device-token.db.test.ts` | killed (4 tests) |

## Differences found and decided

- The layout moved to `backend/` and the deployed line is `origin/qa`; the work is on a new branch from it (design D10).
- The shared K9 port stays synchronous (shared byte for byte with POS); the unit has its own asynchronous port.
- The local stand-in lives in `src/dev/`, not in `test-support/` (it is imported by `compose.ts`).
- K2 tokens are about 1.1 KB, so a K9 batch holds about 50 entries instead of 100 (OQ-E1-13).
- `ClosedDeviceCredentialIssuer` and `ClosedDeviceCredentialVerifier` were deleted: the AWS set issues through ADMIN and
  verifies K2 tokens.
- The customer template removes `ADMIN_ISSUER_URL` and `ADMIN_DEVICE_ISSUE_KEY` from the packaged environment, as it did the
  development key; a customer stack reads both from SSM at start.
