# Step A8 Report - Unit Tests and Database Verification (CC_SUIT_ADMIN)

Date: 2026-12-17. Node 22.22.3 (the shell default is 18.16: run with the Node 22 bin first in `PATH`). Worktree
`.factory-worktrees/027c-wave0-platform-identity/CC_SUIT_ADMIN`, branch `factory/027c-wave0-platform-identity`.
Local PostgreSQL in Docker (55432) and PgBouncer (56432), database `cc_admin`.

## Baseline before the tests (A8.1)

Captured with a one-off script (not committed): row count of every public table and the roles.

| Item | Value |
|---|---|
| `databasechangelog` | 20 rows (18 before this change plus `0019` and `0020`, so +2 as expected) |
| Reference data | `country_profile` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4 |
| Every transactional table | 0 rows (`device_credential`, `device_proof_seen`, `platform_audit`, `signing_key`, `tenant` and the rest) |
| Roles | `admin_app_platform`, `admin_app_tenant`, `admin_migrator` |

## Results

| Check | Result |
|---|---|
| Targeted unit run (A8.2) | all unit tests of `src/issuer`, `src/tokens`, `src/config` and `tests/contracts` pass (they run inside the full unit project) |
| Targeted database run (A8.2) | `npx jest --selectProjects db --runInBand src/issuer src/app`: 12 suites, 208 tests, all pass at the time of the last code change |
| `npm run verify` (A8.3), second run | typecheck, lint, secret scan, changelog check, web isolation, shared drift: ok. Unit: 62 suites, **905 tests passed**. Database: 45 suites, **593 tests passed**. Exit 0 for the pipeline |
| Runtime | unit 23 s; database 739 s in the second run (318 s in the first, which also ran while other processes used the database) |
| Flaky tests | none seen in two full runs |

The first full run had one failure, `src/http/server.db.test.ts` "serves exactly the route table of design D12": the list in
the test did not yet name the three device routes. This is the stated reason of task A7.2 (a count that changed because
the route table changed). The list now holds the three routes and the second run is green.

## State after the tests (A8.4)

The same script was run after `npm run verify`: **identical to the baseline** (changelog 20, the same reference rows, every
transactional table empty, the same three roles). No `db:reset` was needed.

## Mutation spot checks (by hand, each file restored, `diff` empty afterwards)

| Mutation | Suite | Result |
|---|---|---|
| issue without the per-node advisory lock (with 2 parallel issues) | `device-credentials.db.test.ts` | **survived**: the unique index alone hid the race. The test now issues 4 in parallel |
| issue without the advisory lock (4 parallel issues) | same | killed |
| revoke without the node type filter | same | killed (`leaves a credential of the other node type active`) |
| proof age `>` to `>=` | `device-proof.test.ts` | killed |
| proof without the signature check | same | killed |
| proof without the `ath` check | same | killed |
| exchange without mapping the replay violation | `device-token.db.test.ts` | killed |
| exchange with the prune comparison inverted | same | killed |
| credential expiry `<=` to `<` | same | killed |

## Differences found and decided

- `platform_audit.actor_id` is a uuid and a service caller has none: the audit records carry `actor_id` null and the caller id
  in `reason`. The design D4 and the issuance spec were changed before the code (see `design.md`).
- The `httpApi` events and the route count were changed in the same commits as the routes, because the commit hook runs the
  parity test (A6.1 and A6.2 are therefore done with A4.7 and A5.4).
- The exchange limit of 4,096 bytes is checked on the parsed body, because the Lambda adapter has already read it under its
  1 MiB limit; no connection is opened for it.
- Header name: the unit writes `cache-control` in lower case, as the rest of the code; the adapter already adds `no-store`.
