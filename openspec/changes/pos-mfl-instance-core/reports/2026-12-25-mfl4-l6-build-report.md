# M05 build report, MFL run 4, lane l6 (2026-12-25)

Worktree `.factory-worktrees/mfl4/l6/CC_SUIT_MFL`, branch `mfl4/l6` (base `c627b92`). Ten commits, nothing pushed:
`006bbe3` engine, limits, refusal audit; `8fad285` PostgreSQL store, canonical schema, changelog; `919a2ba` conformance over PostgreSQL and the isolation harness;
`6f72474` kill test, fault injection, audit tests; `3e7ecb1` swap test with the Chile plug-in; `390c153` boundaries and lint; `90244a9` fix; `3e6146c` docs; `37e212a` latency tests as a smoke run; `11eead3` self-contained skipped-case check.

## What was built

- `packages/mfl-core/src/engine/`: `createFiscalEngine` (five operations, fixed order of D2), `request-validation.ts` (hand-written mirror of the E7 request schemas, compared with the schemas in a test), `view.ts`, `errors.ts`, `testing/` (in-memory flags, anchor and reads; `test-kit.ts`).
- `src/limits/`: amount with exact decimals, sliding-window rate limiter. `src/audit/`: audited refusal classes, in-process throttled auditor.
- `src/pg/`: `PgSigningStore`, `PgInstanceAdmin` (flags, trusted time, reads, submission result, throttled refusal audit, lease hooks), `assertSchemaEqualsCanonical`, canonical `schema/0001-core.sql` and `0100-audit.sql`, `testing/engine-target.ts` (the target `mfl-core-engine`), `kill-tests/`.
- `services/local-instance/`: changelog `core/0001`, `core/0002`, `audit/0100`, `audit/0101`; `test-support/isolation.registry.ts`; `jest.db.config.cjs`; `tests/engine-swap/`.

## Spec changes (artifacts first, design.md D7.1 to D7.8)

Engine read interface; replay data inside `representation`; canonical schema copied byte for byte (Liquibase mounts only `services/`); advisory lock for the chain; lease `state` `exhausted` and retire-on-install; hand-written request validation; options as functions; conformance on PostgreSQL only (the E6 in-memory store cannot expire or exhaust a lease).

## Real results

| Run | Command | Result |
|---|---|---|
| Unit, mfl-core | `jest -c packages/mfl-core/jest.config.cjs` | 17 suites, 150 tests passed |
| Unit, local-instance | `npm run test:unit -w @cc-suit/local-instance` | 8 suites, 61 tests passed (swap test with the Chile plug-in included) |
| Database, slot | `with-docker-slot.sh jest -c services/local-instance/jest.db.config.cjs --runInBand` | final run: 9 suites, 118 tests passed (an earlier run had 1 failure, a database value reader that refused booleans, fixed in `90244a9`) |
| Conformance | `engine-conformance.db.test.ts` | 59 cases pass, 4 skipped with reasons (FP-X03, X04, X06 `http-binding`; FP-X05 `deterministic`), count by capability equals 33, 8, 1, 3, 3, 1, 5, 5, 3, 1 |
| Store suite | `pg-signing-store.db.test.ts` | 16 cases SS-1 to SS-16 pass; five mutants each fail the case that names them; 500 concurrent takes on 100 numbers give 100 and 400 `lease_exhausted` |
| Kill test | `kill.db.test.ts`, seeds 1 to 100 | passed in 23 s; 141 documents across the 100 runs; after every kill `documents = key records = outbox = document.signed audit entries = last_assigned - first + 1`, no gap, chain verifies, every answer the parent read is in the database |
| Faults | `fault-injection.db.test.ts` | 5 faults (after take, save, outbox, audit, before commit) leave no trace and the resend makes one document; lost response gives `replayed` |
| Isolation | `isolation.isolation.test.ts` | 5 tests green (six tables registered) |
| Gate | typecheck, lint, check:secrets, service-changelogs, openapi, key-guard, bridge-parity (`18 identical, 1 adapted`), ownership, i18n, core-drift, vendor-drift | all exit 0 |
| Mutations (8.3) | limits `>` to `>=`; no outbox write; payload mismatch ignored | each fails its test |

### Latency (reference machine, placeholder target 500 ms local, `architecture.md` OQ-16; recorded, not asserted)

- PostgreSQL, test plug-in, 2,000 sequential: p50 28.7 ms, p95 37.9 ms, 33.1 signs/s. Concurrency 8 x 2,000: p50 86.2 ms, p95 208.9 ms, 76.5 signs/s.
- Chile plug-in (seeded 1,024-bit keys), in-memory store, one process: 2,000 sequential p50 314.5 ms, p95 392.6 ms, 3.0 signs/s; concurrency 8 x 2,000 p50 2,497 ms, p95 3,424 ms, 2.8 signs/s. A Chile sign is CPU-bound in one Node process (about 300 ms), so concurrency only queues. The first measurement overlapped other test runs; re-run alone (20 signs): sequential p50 304.9 ms, concurrency 8 p50 2,303 ms, 3.4 signs/s, so the figure stands. Finding for the S-3 reviewer: one local instance signs about 3 documents per second with this library, below what 24 terminals at peak may ask (OQ-16 placeholders); the cost sits in the signing library, not in the transaction.

## Scenario to test map (8.1)

| Scenario | Test |
|---|---|
| Success, Failure after the number, Failed verification | `create-engine.test.ts` (signs, writes one record each, signer failure, failed verify), `fault-injection.db.test.ts` |
| Kill points, Fault after each step | `kill-tests/kill.db.test.ts`, `fault-injection.db.test.ts` |
| Replay, Reuse, Concurrency | `create-engine.test.ts`; FP-S03 to S06 in `engine-conformance.db.test.ts` |
| Four paths, No capability | `create-engine.test.ts` (registry paths, consult with and without the capability) |
| Fresh instance, Another terminal, Reads do not write | `create-engine.test.ts` (folio, reconcile, consult); FP-F01, FP-R08, FP-C03, FP-R09 |
| Suite, Chile plug-in swap | `engine-conformance.db.test.ts`; `tests/engine-swap/engine-swap.test.ts` |
| Log and error scan | `engine-swap.test.ts` (no key or receiver text); FP-X01 and FP-X02 over PostgreSQL. The engine writes no log line |
| Amount, Rate window, Per terminal, Kind | `limits.test.ts`, `create-engine.test.ts` |
| Terminal time ignored, Clock moved back, Far from the anchor | `create-engine.test.ts` |
| Revoked, Restore pending | `create-engine.test.ts`; FP-S23 |
| Unchecked signature is marked | `create-engine.test.ts` (audit events of the registry paths) |
| Chain verifies and detects tampering | `engine-audit.db.test.ts` (200 signatures, seq 123), `pg-instance-admin.db.test.ts` |
| Refusal audit is bounded, Error atomicity | `engine-audit.db.test.ts` (1,000 refusals give 1 entry, counts unchanged), `refusal-audit.test.ts` |
| Append-only grants | `schema.db.test.ts` |
| Suite, Mutants (pg store) | `pg-signing-store.db.test.ts` |
| Never past the lease, Expiry boundary, Rollback restores | `pg-signing-store.db.test.ts` (counter group) |
| Overlap, Backward lease, Constraints without the adapter | `pg-signing-store.db.test.ts`, `schema.db.test.ts` |
| Harness, Canonical parity, Liquibase twice | `isolation.isolation.test.ts`, `schema.db.test.ts` and `changelog-canonical.test.ts`, second `db-migrate` run (`Run: 0, Previously run: 4`) |

## Findings and requests (nothing added outside the owned paths)

1. `packages/mfl-core/src/index.test.ts` (lane 0B) was edited: the barrel sandbox compiles a copy in a temporary folder and could not resolve `@cc-suit/fiscal-port` once the engine imports it; it now maps the two workspace aliases. Ownership gap, accept or redo at S-3.
2. Request: export one request validator from `@cc-suit/fiscal-port` (the Ajv one reads the file system and cannot go in a Lambda bundle) and delete `engine/request-validation.ts`, which repeats `test-signer/src/validation.ts` (repeated code, found twice).
3. Request: root `tsc` follows a static import of `country-cl` or `signing-cl` into the bridge copies with `exactOptionalPropertyTypes: true` (R2 of l3 still bites): the swap test loads them with `jest.requireActual` and local types, and `services/local-instance/tsconfig.json` switches the flag off for the Jest compile. M06 and M07 hit the same wall for any static import.
4. Request: add `packages/mfl-core` db tests (`src/pg/*.db.test.ts`) and `services/local-instance/jest.db.config.cjs` to the root `test:db` project list, and a `test:kill` script (`packages/mfl-core/package.json` is not an owned path).
5. The lease semantics (retire-on-install, `exhausted` state) are in `PgSigningStore.installLease`; M04 and M06 lease handling must use `installLease` and never insert leases directly.
6. Fiscal port, not amended here: see the list in the handoff (`handoffs/mfl4-l6.md`).
