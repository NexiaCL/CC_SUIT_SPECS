# Step 19: security hardening of the enrolment, credential and lookup isolation

Job: 023-security-fixes-tenant-admin. Worktree `.factory-worktrees/023-security-fixes-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/023-security-fixes-tenant-admin`. Node 22.22.3, Postgres 16 (Docker, `COMPOSE_PROJECT_NAME=job023-tadmin`, `TADMIN_DB_PORT=55434`, `TADMIN_PGBOUNCER_PORT=56434`), jest `--maxWorkers=2` for unit and `--runInBand` for db. The run was resumed after an interruption (network loss, Docker crash): the leftover containers and volume were removed and the database was created again from the changelog (27 changesets, 24 applied in the default contexts).

## Result
Findings M-1, M-2, M-3, M-5, M-6, L-1, L-5, L-6, L-8, L-9 of round 1 are implemented in commits ce55a85, 5c67f94, 4363cec, 22b5078 (code and tests), with the artifacts updated first (task 19.1).

## Commands and real output
- `typecheck`, `lint`, `check:secrets`, `check:changelog`, `check:web-isolation`, `check-shared-drift.sh`: all exit 0.
- `npx jest --selectProjects unit --maxWorkers=2`: **Test Suites: 1 skipped, 107 passed, 107 of 108 total; Tests: 18 skipped, 1381 passed, 1399 total** (first run had 3 failures in `refusal-padding.test.ts`: the test helper returned the start time as the clock reading. Test helper fixed, code unchanged).
- `npx jest --selectProjects db --runInBand`: **72 suites passed, 821 tests passed, 1 failed**. The failure was `tests/db/migrations.db.test.ts` "applies 0 changesets on the second run" with `Exceeded timeout of 120000 ms` (Liquibase container start under load). Run alone: **5 of 5 passed (48 s)**. Treated as a Docker timing flake, not a defect; it is listed as deferred observation.
- Curl checks of group 16 of the original change still describe the routes; this step changes no route shape (429 and the uniform 401 are existing answers). No new curl run was made.

## Items
- M-1: attempt reserved (`pending`) under `pg_advisory_xact_lock` before the lookup; test with 50 parallel wrong PINs (`caps.db.test.ts`).
- M-2: IPv6 /64 source keys (`source-network.ts`), database counters per minute for global, store (`expected_store_id`) and tenant caps (`enrolment_cap_counter`, changeset 0023), given back on success.
- M-3: credential carries `generation` and `cnf`; ingest accepts only the current generation; orphan credential revoked when the exchange does not commit.
- M-5: forced RLS on `terminal_pin_lookup` (changeset 0024), harness registry and privilege matrix updated.
- M-6, L-1, L-6, L-8, L-5: bounded https key-set fetch, `iss`/`typ`/`nbf`, 32 character service key, 400 for a malformed percent path, ports on 127.0.0.1.
- L-9: refusals padded to `ENROL_REFUSAL_MIN_MS` (a rejected key still exceeds it; documented in `docs/security-pin.md`).
