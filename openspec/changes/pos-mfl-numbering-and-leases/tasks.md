# Tasks: MFL numbering and leases (M04)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Database work has three parts per table: failing database test, Liquibase changeset from the tenant-table template, harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L4, wave 1 (second of M03, M04). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-numbering-and-leases/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436, fiscal-config 3400) on `127.0.0.1`; database `mfl_fiscal` only; Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane.
Key hygiene: certificates and CAFs in tests come from the seeded helpers of M01 at run time. Never commit a key, certificate, CAF or passphrase; never paste one in a report. Write text markers split in source.
SII and tax statements stay UNCONFIRMED except `[V S-SII-04]` and `[V S-SII-14]` as quoted in `design.md`.
Frozen inputs read only: E7b OpenAPI and catalogue, E7, E6, M03 changes by name.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory worktree branch (`factory/027-L4`) shared with M03, or create `feature/pos-mfl-numbering-and-leases` from the M03 head
- [x] 0.2 Verify `git branch --show-current`, a clean `git status` and that M03 is committed (`npm run test:unit -w @cc-suit/cloud-kit` green)
- [x] 0.3 Check ports 55436 and 3400 are free; start the database through the slot script; record the baseline (databases, roles, tables of `mfl_fiscal`: `tenant_state`, `k1_event_seen`)

## 1. `packages/numbering` (pure)

- [x] 1.1 Write failing tests for `subtract`, `allocate`, `overlaps` (the three scenarios, plus 200 random cases checked against a naive set-based oracle)
- [x] 1.2 Implement range arithmetic; make pass
- [x] 1.3 Write failing tests for `nextLeaseState` and `nextLedgerState` (full tables: 5 x 4 and 8 x events)
- [x] 1.4 Implement the state machines; make pass
- [x] 1.5 Write failing property test with the seeded generator (`test-support/prng.ts`, xorshift32 with documented seeds 1 to 1,000): invariants I1 to I4 after every operation of up to 200; failing mutation test (overlap-by-one allocator must fail at least one scenario)
- [x] 1.6 Implement the scenario driver and the model (in-memory lease and ledger model built only on this package); make pass; record the number of scenarios and operations run
- [x] 1.7 Write failing tests for `gapsOf` (crash gap, nothing used); implement; refactor

## 2. Envelope encryption (`cloud-kit/src/envelope/`)

- [x] 2.1 Write failing tests: round trip over 10,000 bytes, different IV and ciphertext per call, moved blob (tenant, entity, purpose), tamper of ciphertext, tag and wrapped key, no plaintext-returning export outside `withPlaintext`
- [x] 2.2 Implement `EnvelopeCipher`, `KeyWrapService` port and the software fake with an in-memory master key; make pass; zero buffers after use
- [x] 2.3 Write a failing log-scan test (no plaintext, no data key in logs or errors); make pass

## 3. Database

- [x] 3.1 Write failing database test: the image provides `btree_gist` (`CREATE EXTENSION IF NOT EXISTS btree_gist` succeeds as migrator); if it fails, record the fallback of `design.md` D2 and stop for an artifact update
- [x] 3.2 Write failing schema tests for `legal_entity` (with the six issuer columns and their CHECKs, A-18), `store_binding` (+ head), `certificate`, `caf`, `instance` (cloud row with null `legal_entity_id`, one `cloud` row per tenant), `fiscal_audit`, `idempotency_record`: columns, unique constraints, EXCLUDE on CAF ranges, forced RLS, grants (no UPDATE or DELETE on `fiscal_audit`)
- [x] 3.3 Write changesets `core/0003` to `core/0009` from the template; run `db:migrate` twice (second applies nothing); `check:service-changelogs` green for the ranges
- [x] 3.4 Write failing schema tests for `lease`, `ledger_entry`, `alert`, `alert_settings`, including the three raw-SQL constraint tests (23P01 overlap, 23505 duplicate number, 23514 or 23503 outside lease)
- [x] 3.4a Write failing schema test for `ledger_event_seen` (primary key `(tenant_id, event_id)`, no UPDATE or DELETE grant, forced RLS)
- [x] 3.5 Write changesets `numbering/0100` to `numbering/0103`; make pass
- [x] 3.6 Register all 13 new tables in the isolation harness; failing audit test first (an unregistered table fails); make the isolation suite pass with `--runInBand`

## 4. Entities and conventions

- [x] 4.1 Write failing tests for the shared conventions in `services/fiscal-config/src/http/`: `ETag` and `If-Match` (412, 428), `Idempotency-Key` (replay header, 409 reuse, 24-hour expiry with a fake clock), cursor pagination (limit 1 to 200, default 50, cursor of another operation refused), the audit chain
- [x] 4.2 Implement the conventions; make pass
- [x] 4.3 Write failing tests for the seven legal entity and binding operations (all scenarios of `fiscal-config-entities`, including the four issuer scenarios of A-18: round trip, bounds, bind refused with `details.missing`, bind accepted); write the RUT check against 20 vectors taken from the bridge tests (read at run time when the sibling exists)
- [x] 4.4 Implement them; make pass

## 5. Certificates and CAF

- [x] 5.1 Write failing tests for `importCertificate` and the four other certificate operations (all scenarios, including at-rest scan by `COPY` and the all-operations response and log scan)
- [x] 5.2 Implement certificate import with `node-forge` (exact pin as in `signing-cl`), metadata mapping of the 20 properties, `DeliveryScheduler` port and fake; make pass
- [x] 5.3 Write failing tests for `readCafMetadata` and `importCaf` (valid, six refusals, three layouts, `frma_unchecked` audit, no `RSASK` in any output)
- [x] 5.4 Implement `readCafMetadata` (`fast-xml-parser` 5.12.1) and `importCaf`; profile data `cafValidityMonths` 6; make pass
- [x] 5.5 Write failing tests for `getCaf` counts and the filters of `listCafs`; implement; refactor

## 6. Leases, ledger, alerts

- [x] 6.1 Write failing database tests: sequential grants, 20 concurrent grants (10 succeed, ranges partition 1 to 1,000), capacity alert, one active lease per type, `allowCafSplit` false, inactive instance, suspended tenant
- [x] 6.2 Implement `grantLease` (lock order, `allocate`, insert, schedule) and `listLeases`, `getLease`, `revokeLease`; make pass
- [x] 6.3 Write failing tests for defaults (size 10,800 recomputed in the test, expiries 604,800 and 2,592,000) and for `requestLease`, `returnLease` (frees the tail, nothing used, repeat safe, expired never returned), `evaluateLeases`
- [x] 6.4 Implement them and the expiry job entry points (scheduled handler and CLI `npm run leases:evaluate`); make pass
- [x] 6.5 Write failing tests for ledger operations (summary sums, all-or-nothing annulment) and for `apply` through the `LedgerFeed` port with its fake (event mapping of design D6, idempotency per `eventId`, transitions); implement; make pass
- [x] 6.5a Write failing contract and database tests for the real adapter, the handler of `applyLedgerEvents` (S-1 amendment A-17): replay the E7b examples `applyLedgerEvents.success` and `applyLedgerEvents.alert_raised`, the seven scenarios of `lease-and-ledger` "The ledger feed is the operation", credential checks (audience, subject kind, scope; A-23), 200 events limit and a 201-event request refused; implement `src/ledger/apply-ledger-events.handler.ts` and register the route; make pass
- [x] 6.5b Write failing tests for `ensureCloudInstance` and the `onTenantActivated` registration (scenario "Activation creates it once", repeated replay, the tenant of M03 test fixtures); implement; make pass
- [x] 6.6 Write failing tests for alerts (thresholds 2,161 to 540 at 10,800, idempotent opening, resolution, acknowledge states, lead times 23 h and 25 h, 29 and 31 days, settings validation, override, version 1 default as in the E7b example); implement; make pass
- [x] 6.7 Run a 5,000-grant stress test (database, `--runInBand`): 5,000 sequential grants of 1 to 20 numbers over 50 CAFs of 100,000 numbers; assert the exclusion constraint never fired, held ranges are disjoint and the summary sums; record runtime

## 7. HTTP surface and OpenAPI conformance

- [x] 7.1 Write failing test `services/fiscal-config/tests/openapi-conformance/fiscal-config-conformance.test.ts` and its `.db.test.ts` sibling (the root `tests/openapi/**` belongs to lane 0B; the unit file covers routes, permissions before any tenant transaction, closed requests and examples, the sibling the response schemas of the real handlers and the coverage of the error codes, `cors.test.ts` the CORS lists): all 26 operations of `fiscal-config.v1.yaml` have a route, method and path equal to the file, request and response of each success example validate against the schemas (ajv), every `x-error-codes` entry that this service can raise is asserted by at least one test (per code, and per answer by the harness check), and the permission of `x-permission` is enforced
- [x] 7.2 Wire the 26 handlers into the router (permission, tenant state, token verification of M03); make pass
- [x] 7.3 Write failing test: no response schema or log line of any operation contains the markers of key material; make pass
- [x] 7.4 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `check:openapi`, `scripts/check-lane-ownership.mjs L4`

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [x] 8.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 8.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 9. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [x] 9.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [x] 9.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [x] 9.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [x] 9.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [x] 9.6 Write the report `openspec/changes/pos-mfl-numbering-and-leases/reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [x] 9.7 Mark this step complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the 26 operations of `fiscal-config.v1.yaml` and the operation `applyLedgerEvents` (A-17) on `127.0.0.1:3400` against `mfl_fiscal`. Tokens are generated by the test helper and never pasted into the report.

- [x] 10.1 Start the dev server through the slot script; create a tenant row by replaying the golden `tenant-activated` event
- [x] 10.2 With a `fiscal-admin` token: `curl -i -X POST /v1/legal-entities` (201, `ETag`), `GET` it, `PATCH` with a stale `If-Match` (412), `PATCH` with no header (428), `POST` with the same `Idempotency-Key` twice (second has `Idempotency-Replayed: true`)
- [x] 10.3 `curl` import of a seeded certificate and a seeded CAF (generated at run time into a temporary directory removed afterwards): 201 with metadata; list and get show no secret; an `auditor` token gets 403 on both imports
- [x] 10.4 `curl` `POST /v1/leases` three times (ranges 1 to 100, 101 to 200, 201 to 300), `GET /v1/ledger/summary`, `POST /v1/ledger/annulments` with a conflicting number (409, nothing changed), `GET /v1/alerts`, and `POST /v1/ledger/events` with a service credential of audience `mfl-fiscal-config` and subject kind `outbox` minted by the CLI into a shell variable (200 with `applied`, then the same body: `duplicate`; with a user token: 401)
- [x] 10.5 A token of another tenant reads each id created above: 404 every time
- [x] 10.6 Restore the database (harness reset) and record commands and statuses, with no token, key or passphrase text, in the report

## 11. E2E Testing with Playwright MCP

- [x] 11.1 Record N/A: no user interface in this change. The console (M13) has its own Playwright specs, run in wave 6 (P23)

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 Update `services/fiscal-config/README.md` and `packages/numbering/README.md` (state machines, invariants, constraints, lease defaults, runbook for an expired lease), and `packages/cloud-kit/README.md` (envelope cipher) with commands copy-pasted from a green run
- [x] 12.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 12.3 Run `openspec validate pos-mfl-numbering-and-leases --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
