# Tasks: MFL certificate delivery and rotation (M12)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset (range 0200 to 0299), harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L16 (second of M11, M12), wave 5. Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-certificate-delivery-rotation/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436, fiscal-config 3400, local instance 3401) on `127.0.0.1`; database `mfl_fiscal` (the extension tests use `mfl_local` as in M06); Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane (`jose` is already a dependency of M06; fiscal-config adds it as an exact pin; report it).
Key hygiene: certificates, CAFs, device and encryption keys, passphrases are generated at run time into a temporary directory and removed; never committed, logged or pasted. Test the no-export rule, do not assume it.
Services never import services (E6 D10): cross-service behaviour is tested against the shared schema `delivery-plaintext.v1.schema.json` (read as a file) and by sequence at P23, not by imports.
Frozen inputs read only: E7b (including the cloud bundle operations of S-1 amendment A-16 and the audience of A-23), E1, E7, M03, M04, M06, M07 changes by name. `openapi/**` is not edited.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L16`) shared with M11
- [ ] 0.2 Verify `git branch --show-current` and a clean `git status`; M11 committed
- [ ] 0.3 Confirm earlier waves are merged: M04 `DeliveryScheduler` port and `instance` table, M06 `delivery-plaintext.v1` with `effectiveFrom` and `lease`, `InstanceIdentity.setBinding`, host superset and backends, M07 `CloudProvisioningSource` and `importItems`, M03 `verifyInstanceCredential` with audience `mfl-fiscal-config` (A-23)
- [ ] 0.4 Check ports are free; start the database through the slot script; record the baseline (databases, roles, tables of `mfl_fiscal` after M04)

## 1. Tables and issuer port

- [ ] 1.1 Write failing schema tests for the seven tables (columns, unique constraints, partial unique per open rotation, forced RLS, grants, no UPDATE or DELETE on `environment_change`); write changesets `provisioning/0200` to `0206`; register in the harness; run `db:migrate` twice; `check:service-changelogs` for the range
- [ ] 1.2 Write failing tests for `DeviceCredentialIssuer` (HTTP adapter against a fake server: issue body of E1 D4, `x-service-key` header, revoke body, 503 mapping) and the fake; implement; make pass

## 2. Codes and claim

- [ ] 2.1 Write failing tests for code creation and listing (entropy recomputed, 10,000 distinct, alphabet, store not bound, text never listed, revoke idempotent)
- [ ] 2.2 Implement codes; make pass
- [ ] 2.3 Write failing tests for the claim: uniform refusal over five causes, lock after 5, rate limit 10 per minute per source, key refusals (five cases), issuer down keeps the code, happy path with issuer fake body check, initial delivery, credential appears only in the claim response
- [ ] 2.4 Implement the claim in one transaction (instance creation, issuer call, code use, deliveries); make pass

## 3. Sealed delivery

- [ ] 3.1 Write failing tests for the builder with run-time EC and RSA 3,072-bit keys: both algorithms decrypt to a plaintext valid against `delivery-plaintext.v1.schema.json` (read from `services/local-instance/src/custody/` as a file), header binding, manifest hash, plaintext not in database, logs or heap strings
- [ ] 3.2 Implement `buildSealedDelivery` with `EnvelopeCipher.withPlaintext` and `jose`; zero buffers; make pass
- [ ] 3.3 Write failing tests for `listInstanceDeliveries`, `getDeliveryContent` (scope matrix, states, 72-hour life with a fake clock), `acknowledgeDelivery` (installed, mismatch, failed); implement; make pass
- [ ] 3.4 Write failing nightly-expiry test (`provisioning:expire` deletes past-life ciphertext); implement; make pass
- [ ] 3.5 Write the inventory and response-scan tests of the no-export rule across all operations of both fiscal-config OpenAPI files; make pass

## 4. Instances, leases, revocation

- [ ] 4.1 Write failing tests for `listInstances`, `getInstance` (ETag), `revokeInstance` (all effects, idempotent, revoked instance gets `INSTANCE_REVOKED`)
- [ ] 4.2 Implement them with the issuer revoke call and the delivery cancellation; make pass
- [ ] 4.3 Write failing tests for `requestLease` (consumption applied first, no overlap, delivery with the lease id) and `returnLease` (gap listing, repeat safe, scope); wire the M04 domain functions to the routes; make pass

## 5. Rotation and revocation of certificates

- [ ] 5.1 Write failing tests for `startCertificateRotation` (targets, one open rotation, refusals, first activation), completion rule, one instance behind, failed acknowledgement, the 72-hour failure rule with a fake clock, partial unique index by raw SQL
- [ ] 5.2 Implement rotation, targets, completion and failure, and the `DeliveryScheduler` real implementation (lease, revocation, rotation, cloud items); make pass
- [ ] 5.3 Write failing tests for certificate revocation deliveries (three holders and the cloud, manifest holds no secret, issuer not contacted); implement; make pass
- [ ] 5.4 Write failing tests for the two cloud operations (S-1 amendment A-16; scenarios of "The cloud instance reads one bundle and acknowledges it" except the adapter one): `buildCloudBundle`, `applyCloudAck`, the credential matrix of audience `mfl-fiscal-config` and `instance_kind` (A-23), `INSTANCE_REVOKED`, idempotent acknowledgement, `DELIVERY_FINGERPRINT_MISMATCH`, revocation item, rotation `cloud.state` transitions, the E7b examples `getCloudProvisioningBundle.success`, `.revocation`, `acknowledgeCloudProvisioning.success`, `.failed` validate the answers; implement the two handlers in `src/provisioning/cloud/` and register their routes (not `applyLedgerEvents`, which is M04's); make pass

## 6. Environment guard

- [ ] 6.1 Write failing tests for every scenario of `signing-environment-guard` (gate closed, prerequisites, active leases, acknowledgement and reason, permission and `If-Match`, successful switch with history and audit, back to certification, build-time mixed environments)
- [ ] 6.2 Implement `set-environment.ts`, the flag parameter (default off, per-stage params file) and the history; make pass; write the static single-writer test
- [ ] 6.3 Write failing test that documents signed in certification keep their environment after a switch (uses the M05 engine with the seeded custody in the local extension tests); make pass

## 7. Local and cloud extensions

- [ ] 7.1 Write failing tests for the claim CLI with a fake fiscal-config server (keys generated through the identity, credential and binding stored, only the instance id printed, the code not in logs)
- [ ] 7.2 Write failing tests for the delivery poller with the real M06 custody and lease installer (certificate delivery, lease delivery, wrong environment refused, revocation removes the item, rotation with `effectiveFrom` switch moment, `failed` acknowledgements with codes)
- [ ] 7.3 Implement the CLI, poller, lease-need handler (`requestLease`, `returnLease` with skipped numbers) and environment binding; make pass; register through `asLocalHost` only
- [ ] 7.4 Write failing tests for the cloud `CloudProvisioningSource` over the `FiscalConfigInvoker` fake (items, leases, acknowledgement, rotation, revocation, no re-pull of acknowledged ids) and for the real `HttpFiscalConfigInvoker` against the fiscal-config handlers in process (scenario "Cloud adapter end to end"; credential of audience `mfl-fiscal-config`, never logged); implement; make pass
- [ ] 7.5 Write the conformance of both extensions with the E6 fake host: registrars keep their frozen signature, no file outside the owned paths changes
- [ ] 7.6 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `check:openapi`, `scripts/check-lane-ownership.mjs L16`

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
- [ ] 9.6 Write the report `openspec/changes/pos-mfl-certificate-delivery-rotation/reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 9.7 Mark this step complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the dev servers of fiscal-config (3400) and the local instance (3401) with the fake issuer. Tokens, codes, keys and passphrases are generated at run time and never pasted into the report.

- [ ] 10.1 Start the database, the fake issuer, fiscal-config and the local instance through the slot script; seed a tenant, a legal entity with a seeded certificate and CAF, and a store binding
- [ ] 10.2 `curl -i -X POST http://127.0.0.1:3400/v1/stores/{storeId}/provisioning-codes` with an administrator token: 201 once; the same `GET` lists the code without text; with an `auditor` token: 403
- [ ] 10.3 Run the claim CLI on the local instance; `curl -i -X POST .../v1/claims` was called by it; check that the fake issuer received `branch_server`; `curl .../v1/instances` shows the instance `active`; a second claim with the same code: 401 `PROVISIONING_CODE_INVALID`
- [ ] 10.4 With the instance token: `curl .../v1/instances/{id}/deliveries` lists the certificate delivery; run the poller once; `curl -X POST .../leases` (console) grants a lease; the poller installs it; `POST http://127.0.0.1:3401/fiscal/v1/sign` with a registered test terminal signs a receipt in range
- [ ] 10.5 `curl -X POST .../v1/legal-entities/{id}/certificate-rotations`, run the poller, confirm completion; `curl -X PUT .../environment` to `production` with the flag off: 409 `PRODUCTION_BLOCKED`; `POST .../instances/{id}/revocation`: the next `getDeliveryContent` and `requestLease` calls are refused
- [ ] 10.6 Restore the database to the baseline, stop servers, `db:destroy`; record commands and statuses with no token, code, key or passphrase text

## 11. E2E Testing with Playwright MCP

- [ ] 11.1 Record N/A: no user interface in this change. The provisioning screens belong to M13; Playwright runs in wave 6 (P23)

## 12. Update Technical Documentation (MANDATORY)

- [ ] 12.1 Update `services/fiscal-config/src/provisioning/README.md` (codes, deliveries, rotation, environment guard, runbooks; the service README belongs to lane L4), `services/local-instance/src/extensions/provisioning/README.md`, `services/cloud-instance/src/extensions/provisioning/README.md` with commands copy-pasted from a green run
- [ ] 12.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 12.3 Run `openspec validate pos-mfl-certificate-delivery-rotation --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
