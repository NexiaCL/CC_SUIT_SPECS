# Tasks: MFL local instance (M06)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset from the template (numbers from `core/0010`), harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L6, wave 2 (second of M05, M06). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-local-instance/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; host ports from the environment (3401, 55436) bound to `127.0.0.1`; Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane (new dependency `jose`, exact version chosen at build with `npm view jose version`, and `@types/express ^5`, `supertest ^7` already pinned by E6; tell the orchestrator).
Key hygiene: certificates, CAFs, device keys, TLS certificates and sealing keys are generated at run time into a temporary directory removed at the end. Never commit or paste one. Write text markers split in source.
Frozen inputs read only: E1, E7, E7b, E6, M05 changes by name; `vendor/k2/` fixtures (E6 mechanism, orchestrator copy at the end of wave 0 after E1 merges, S-1 amendment A-20; never `contracts/consumed/k2/`). `src/extensions/**` and `openapi/**` are not edited.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L6`) shared with M05
- [ ] 0.2 Verify `git branch --show-current`, a clean `git status` and that M05 is committed (`npm run test:unit -w @cc-suit/mfl-core` green)
- [ ] 0.2a Confirm `vendor/k2/` is populated (no `PENDING` marker) and `bash scripts/check-vendor-drift.sh` is green; if not, stop and report to the orchestrator (do not copy by hand)
- [ ] 0.3 Check ports 3401 and 55436 are free; start the database through the slot script; record the baseline (databases, roles, tables of `mfl_local` after M05)

## 1. Server skeleton and envelopes

- [ ] 1.1 Write failing supertest tests: unknown operation (three paths), 405, body limits on both groups, the two envelopes not mixed, `Cache-Control: no-store`, `X-Fiscal-Port-Version`, `/healthz` body
- [ ] 1.2 Write the two route groups on the neutral handler and `toExpressHandler`; make pass
- [ ] 1.3 Write failing tests for `config.ts` (defaults, TLS start rules, refuse `0.0.0.0` without a certificate, pin printing); implement; make pass
- [ ] 1.4 Write failing tests for health and status (degraded, database down, rate limit 121st, blockers list); implement; make pass

## 2. LAN authentication

- [ ] 2.1 Write failing tests with the E1 fixtures read from `vendor/k2/` (token, key, proof): golden request accepted; a token whose `cnf.jkt` has no registration gives the uniform 401 and the log reason `KEY_UNKNOWN`; the ten single-fault variants each 401 with equal body; token grace 3,600 and 86,401; wrong store; replay memory of 100,000 entries; log scan
- [ ] 2.2 Implement the proof verifier (`node:crypto` ES256 with `dsaEncoding: 'ieee-p1363'`, RFC 7638 thumbprint, base64url hashes) and the `jti` store with capacity and no eviction of live entries; use the cloud-kit device verifier with `exp` grace; make pass
- [ ] 2.3 Write failing database tests for `registration_code` and `device_registration` (columns, forced RLS, unique active registration per terminal); write changesets `core/0010`, `core/0011`; register in the harness; make pass
- [ ] 2.4 Write failing route tests for the five `/instance/v1` device operations (all scenarios: happy path with the body `{ code, devicePublicKey }` (A-1), old member `publicKey` refused, uniform refusal over 5 causes, lock after 5, key checks with 422 `DEVICE_KEY_MISMATCH`, re-registration, renewal and expiry, administrator permissions, `AUTH_UNAVAILABLE`, entropy 59.5 and 1,000 distinct codes)
- [ ] 2.5 Implement them (code generator from `node:crypto` `randomInt`, HMAC under the instance pepper, one transaction for registration); make pass
- [ ] 2.6 Write the pinning test: revoke the registration and the next request fails at once; make pass

## 3. Sealed key custody and identity

- [ ] 3.1 Write failing tests for the sealing layer (round trip, AAD binding, moved row, wrong key file, missing file locks signing and keeps reads) and tables `custody_item`, `identity_item` (changesets `core/0012`, `core/0013`, harness)
- [ ] 3.2 Implement the sealing layer and `SealedKeyCustody.describe`, `open`, `remove`; the loader decrypts only inside the `createKeyHandle` callback; make pass
- [ ] 3.3 Write the delivery test helper that produces `delivery-plaintext.v1` and seals it with `jose` to the instance key (this is the encrypt side that M12 will own; here it lives under `tests/support/`); failing tests for `install` (success, wrong `deliveryId`, wrong `kid`, fingerprint mismatch, extra member, version 2, both algorithms)
- [ ] 3.4 Implement `install` with `jose` and the JSON schema `delivery-plaintext.v1.schema.json` (closed); make pass
- [ ] 3.4a Write failing tests for `effectiveFrom` handling (both certificates kept, selection by time) and the required `lease` member; extend the schema and `install`; make pass
- [ ] 3.5 Write failing tests for CAF selection by number (ranges 1 to 100 and 101 to 200; number 150; number 300 gives `CAF_ERROR`) and for revoked or expired certificates; implement; make pass
- [ ] 3.6 Write failing tests for `InstanceIdentity` (public JWK shape, stable thumbprint, P1363 proof, sealed credential, binding set once) and `K2TokenClient` (exchange, renew at 480 s of 600, backoff 5 10 20 with jitter bounds, log scan); implement with a fake issuer; make pass
- [ ] 3.7 Write the at-rest scan test (dump the three tables and the sidecar; no passphrase, `PRIVATE KEY`, `RSASK`, PKCS#12 bytes) and the export-members scan; make pass

## 4. Lease handling and restore

- [ ] 4.1 Write failing tests for `LeaseInstaller` (install, backward lease refused, audit event) and `LeaseNeeds` (low balance at 2,160 not 2,161, expiring within 24 hours, exhausted) with a fake clock; implement; make pass
- [ ] 4.2 Write failing tests for the sidecar (atomic write with temp, `fsync`, rename; HMAC; tamper; missing with history; unwritable after commit) and the restore guard
- [ ] 4.3 Write the restore end-to-end database test (dump with `pg_dump` through the slot-script container, sign 50, restore, restart the engine, refuse, install `10,801 to 21,600`, sign 100, no reuse); make pass; this is acceptance R-1 (e)
- [ ] 4.4 Measure and record signing latency p50 and p95 for 1,000 sequential signs with and without the sidecar (report only)

## 5. Relay

- [ ] 5.1 Write failing tests with a fake outbox server (normal 250 documents in 100, 100, 50; maximum-size body below 4,194,304; duplicate acks; `NUMBER_CONFLICT` stays unrelayed with audit; outage of 10 minutes with a fake clock and recovery exactly once in order; paused when revoked or no token)
- [ ] 5.1a Write failing tests for the settings rules (S-1 amendment A-19, the four scenarios of "Settings come from the relay answer"): `settings()` null before the first answer, operator fallback, newest `version` wins, failure keeps the cache, no request to the settings operation
- [ ] 5.2 Implement `HttpSubmitter` (with `settings()` and `effectiveSettings()` and the two config values), the relay loop with backoff and jitter bounds, the status poll (every 30 s) and `applySubmissionResult`; make pass
- [ ] 5.3 Write failing test for `relay.backlog` and `oldestUnrelayedAt` in status; implement; make pass

## 6. Host superset and extension seam

- [ ] 6.1 Write failing tests for `asLocalHost` (E6 fake host throws, server host returns services) and that `src/extensions/**` is byte-identical to the E6 stubs (hash test)
- [ ] 6.2 Implement `host.ts` and the composition in `server.ts`; make pass; write the README section that M08, M10 and M12 follow
- [ ] 6.3 Write failing tests for `ItemStore` (Pg implementation passes a shared conformance with an in-memory one) and `LeaseSink`, and for the backend registry rules (setters only during registration, role standby keeps relay and migration off until the promotion signal); implement `src/backends/`; make pass

## 7. Conformance through HTTP and the image

- [ ] 7.1 Write the `mfl-local` target (real server on an ephemeral port, test terminal registered through the routes, `createHttpFiscalPort` with token and proof, `ConformanceControl` through `PgInstanceAdmin`); run until 57 cases pass and 6 are skipped with reasons
- [ ] 7.2 Write the failing sweep for FP-X01 to FP-X07 over HTTP (no markers, `X-Fiscal-Port-Version`, 413, export route 404, no credential 401); make pass
- [ ] 7.3 Build the image through the slot script; run `npm run check:image`; confirm uid 10001, `HEALTHCHECK` healthy, and no key file or marker; record the image size
- [ ] 7.4 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `check:image`, `scripts/check-lane-ownership.mjs L6`

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 8.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 8.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [ ] 8.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 9. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 9.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [ ] 9.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [ ] 9.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [ ] 9.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [ ] 9.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [ ] 9.6 Write the report `openspec/changes/pos-mfl-local-instance/reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 9.7 Mark this step complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the container `local-instance` on `127.0.0.1:3401` (profile `local` of `scripts/compose.sh`) with a test terminal, a test issuer and a seeded delivery. Tokens, proofs, keys and codes are generated at run time and never pasted into the report.

- [ ] 10.1 Start the container through the slot script with a generated test TLS certificate and the sealing key in a temporary mounted file; read the printed `pin-sha256`
- [ ] 10.2 `curl -i --cacert <test cert> https://127.0.0.1:3401/healthz` returns 200; `curl -i .../instance/v1/health` returns 200 `ok` or `degraded` with no tenant data; `curl -i .../fiscal/v1/` returns 404 `UNKNOWN_OPERATION`
- [ ] 10.3 `curl -i -X POST .../fiscal/v1/sign` with no credentials returns 401 `UNAUTHENTICATED`; with a token and no proof returns 401 with the same body
- [ ] 10.4 Issue a registration code (`POST /instance/v1/registration-codes` with a test user token), register the test terminal, then `POST /fiscal/v1/sign` with the token and a generated proof returns 200 with a number; the same key again returns `replayed`; `GET /instance/v1/status` shows `signing.ready` true
- [ ] 10.5 Revoke the registration (`POST /instance/v1/devices/{terminalId}/revocation`) and repeat the sign: 401 at once
- [ ] 10.6 Stop the container, restore the database to the baseline, `db:destroy`, and record commands and statuses (no token, proof, key, code or pin secret text) in the report

## 11. E2E Testing with Playwright MCP

- [ ] 11.1 Record N/A: no user interface in this change. The registration code screen belongs to M13 and the terminal screen to P04; Playwright runs in wave 6 (P23)

## 12. Update Technical Documentation (MANDATORY)

- [ ] 12.1 Update `services/local-instance/README.md` (routes, config table, TLS and pin, sealing key, sidecar, relay numbers, host superset for extension lanes, delivery plaintext schema) with commands copy-pasted from a green run
- [ ] 12.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 12.3 Run `openspec validate pos-mfl-local-instance --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
