# Step 9: unit tests and database state (M06, lane l6c, run 6)

Date 2026-12-25. Worktree `.factory-worktrees/mfl6/l6c/CC_SUIT_MFL`, branch `mfl6/l6c`, Node 22.22.3, `BRIDGE_DIR` set. Docker through `scripts/with-docker-slot.sh`, project `mfl6-l6c`, Postgres 55446, PgBouncer 56446, bound to 127.0.0.1.

## 9.1 Baseline

Started with `npm run db:up` and `npm run db:migrate`. Databases `mfl_cloud`, `mfl_fiscal`, `mfl_local`, `mfl_outbox`, `postgres`; roles `mfl_cloud_app`, `mfl_fiscal_app`, `mfl_fiscal_job`, `mfl_local_app`, `mfl_migrator`, `mfl_outbox_app`, `postgres`. Tables of `mfl_local` after the changelogs: `audit_entry`, `custody_item`, `databasechangelog`, `databasechangeloglock`, `device_registration`, `identity_item`, `instance_flags`, `instance_lease`, `outbox_row`, `registration_code`, `signed_document`, `signing_key_record` (12; `identity_item` is new in this run, changeset `core/0013`). All four databases together: 37 listed tables, saved for the comparison below.

The baseline was taken twice. The first environment was reset once with `npm run db:reset` (see 9.3, the one red the first full run had); the comparison uses the second, taken after `db:destroy`, `db:up`, `db:migrate`.

## 9.2 Targeted tests

| Run | Result |
|---|---|
| `local-instance` workspace unit tests | 21 suites, 180 passed |
| local-instance database project (custody install, restore, relay, wiring, identity items, isolation, devices, leases latency) | all passed inside the full `test:db` below |
| signing-cl `pkcs12` | 3 passed (the reader and its test now sit in `key-use.ts` and `tests/pkcs12.test.ts`) |
| the five mutations of step 8.3 | each made the matching test fail |

## 9.3 Full verification

`npm run verify` stops at the known `shared-files` red, so the 19 steps were run singly:

| Step | Result |
|---|---|
| node-major, typecheck (root and the workspaces, including the new `local-instance` script), lint, secrets, service-changelogs, openapi, shared-drift, key-guard, ownership, i18n, core-drift, vendor-drift | exit 0 |
| bridge-parity | exit 0 after `readPkcs12` moved from a new file into `key-use.ts` (the first attempt reported `UNLISTED_FILE pkcs12.ts`) |
| unit-tests | root: 77 suites, 76 passed, 1 failed (`tests/scaffold/shared-files.test.ts`, the known red); 1,123 tests passed, 1 skipped. Workspaces (run separately because the chain stops at the root failure): cloud-kit 116, country-cl 91, fiscal-port 476 (1 skipped), mfl-core 150, numbering 94, signing-cl 128, test-signer 287, cloud-instance 13, fiscal-config 211, local-instance 180, outbox 8: all passed |
| web-tests, web-build, web-build-check | exit 0 |
| image-check | exit 1: `/healthz did not answer 200 within 30 s`. The script starts the image on `0.0.0.0` with no certificate, which the start rule of D2 refuses (rule built in run 5). Not editable here (`scripts/**`). The image itself was built, run configured, scanned (0 findings) and probed by hand: step 10 report |
| db-tests (`npm run test:db`, three projects) | first full run: 41 suites, 40 passed, 1 failed (`evaluate-leases.db.test.ts`, 2 tests, `permission denied for database mfl_fiscal`). Cause: my `npm run db:reset` recreated the databases without the database-level `CONNECT` grant of the job role. After `db:destroy`, `db:up`, `db:migrate` that suite passed alone (5 tests) and the second full run passed: **41 suites, 385 tests, 0 failed, 11 min 58 s** (the first run took 11 min 59 s) |
| `npm run test:db:kill` | 1 test (seeds 1 to 100) passed, 24 s |

Flaky tests: none seen. Observation for the orchestrator: `scripts/db-reset.sh` loses that grant; use `db:destroy` plus `db:up` instead.

## 4.4 Signing latency (report only)

1,000 sequential signs each, the engine with the Chile plug-in, a real PKCS#12 keystore and CAF opened through the sealed custody, Postgres 55446, a 1,024-bit test key (a real certificate has a longer key and signs more slowly), one laptop, no other load:

| Variant | p50 | p95 |
|---|---|---|
| without the sidecar write | 423.6 ms | 455.6 ms |
| with the sidecar write (temp file, `fsync`, `rename`) | 447.8 ms | 561.5 ms |

The sidecar adds about 24 ms at p50 and about 106 ms at p95 on this disk. The gate runs the same test with 100 signs (432 and 460 ms p50).

## 9.4 Post-test state

Databases, roles and the 37 tables of the four databases are equal to the baseline (`diff` empty). The isolation harness and the restore test leave the tables owned by `mfl_migrator`; the restore test originally used `pg_restore --no-owner`, which handed them to `postgres` and broke the next file, so it keeps the owners now.

## 9.5 Teardown

`npm run db:destroy` exit 0. Afterwards `docker ps -a`, `docker volume ls`, `docker network ls` and `docker images` list no `mfl6` resource, and nothing listens on 55446, 56446 or 3401.

## 11.1 and 12.2

11.1: not applicable, this change has no user interface. 12.2: the differences found by the build and the list of what no S-1 contract or owned path provides are in `design.md`, section "Build notes (runs 5 and 6)".

## Not done in this run

7.1 (the 57-case conformance over HTTP) and 7.2 (the FP-X01 to FP-X07 sweep over HTTP): the target needs a settable clock, limits, a rate-limiter handle and a second registered terminal in the wiring; the base capability alone runs 29 cases with the Chile plug-in. 7.3 is partial (image built, uid 10001, healthy, scan clean, size 167 MB) because `check:image` is red for the reason above; 7.4 therefore stays open. 6.3 stays open too: `SealedKeyCustody` is not built on the `ItemStore` seam and `local.leaseInstaller` returns the real installer, so the scenario "Backend seams" (custody and the installer use the fake stores an extension chose) is only met for the identity items (`BackendRegistry.itemStore()` feeds `InstanceIdentity`) and the delivery lease sink (`BackendRegistry.leaseSink()` replaces the installer inside `custody.install`). The relay and migration switch is the `background()` flag, tested without a running relay. 9.7 stays open for the two reds above (`shared-files`, `check:image`).
