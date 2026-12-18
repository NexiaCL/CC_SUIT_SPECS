# Tasks: Device credential and device access token (K2 extension)

Requirements live in `specs/*/spec.md`; rationale, wire shapes, claims and open questions in `design.md` (cited as D1 to
D12 and OQ-E1-n). Specs only here: the application code is written when the tasks are applied. TDD in strict order for
every item: write the failing test, implement, refactor. One small step at a time. English only. Read
`openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md` before applying.

**Parallel work.** Groups **A** (CC_SUIT_ADMIN, agent `cc-admin-agent`), **T** (CC_SUIT_TENANT_ADMIN, agent
`cc-tenant-admin-agent`) and **M** (CC_SUIT_MAESTRA, agent `cc-maestra-agent`) touch only their own repo, share no file
and can run on three builders at the same time. Task ids carry the group letter. Each group has its own Step 0 and its
own mandatory steps in order. Group **X** runs after A, T and M. Paths in a group are relative to that group's repo.

**Gate between groups.** A1 (contract files) is the first thing built and is committed first. T and M code groups
(`T2` onwards, `M2` onwards) start when A1 is on the integration branch of ADMIN, because they copy its files. T1 and M1
(setup and tests against the examples of the design) can start at once. A5 (exchange route) is not needed by T and M:
they use the fixtures and their own fakes. Lane 0C order inside the lane: E0, then this change in ADMIN, TENANT_ADMIN,
MAESTRA, then E2 (`parallel-plan.md` section 5).

**Mandatory steps adapted.** Unit tests and database state: applicable (ADMIN uses a Docker slot, tests run through
`scripts/with-docker-slot.sh` when it exists in the repo, `jest --maxWorkers=2`, DB tests `--runInBand`, DB ports bound
to `127.0.0.1`, `COMPOSE_PROJECT_NAME=027-<repo>`). curl: applicable to ADMIN and TENANT_ADMIN, against the local
harness and `serverless invoke local`; MAESTRA: only the feed with a golden token. Playwright: N/A for A and M (no UI);
applicable to T (the existing fleet and resilience specs, no traces with credentials). Reports go in
`openspec/changes/pos-device-credential-k2-extension/reports/`.

Rules for every group: no secret, key or credential in any commit; tests that run git drop the `GIT_*` environment
variables; Serverless 3.40.0 resolves `${ssm:}` in every loaded params file, so new parameters go in the per-stage
params files; CORS is not touched; the shared drift check (`bash scripts/check-shared-drift.sh`) stays at exit 0.

## Part A: CC_SUIT_ADMIN

## A0. Setup, create feature branch (MANDATORY - FIRST STEP)

- [x] A0.1 In `../CC_SUIT_ADMIN` use the factory branch `factory/027-0C` (do not create a second branch; outside the factory create `feature/pos-device-credential-k2-extension`) (worktree branch factory/027c-wave0-platform-identity)
- [x] A0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green. Record the baseline counts (baseline: 613 unit tests green after repackaging a stale .serverless zip; db suites green)
- [x] A0.3 Record in the report notes: the route count of `ALL_ROUTES`, the last changeset number (`0018`), the K2 files in `contracts/k2/`, and that `examples/jwks.json` holds values no private key backs (its `k2` modulus is 2,016 bits) (ALL_ROUTES from staff, country profile, tenant, K1 pull, JWKS, reissue, tenant auth, tenant self, support grant, audit modules; last changeset before E1 was 0018; K2 files before: access-token-claims and jwks schemas plus examples/jwks.json; old jwks example replaced)

## A1. Contract files and generator (FIRST BUILD STEP, released as `k2-device-v1.0.0`)

- [x] A1.1 Write failing contract tests in `tests/contracts/k2-device-contract.test.ts` for the extended claims schema: the scenarios of `k2-device-contract-fixtures` "Conditional rules", "Device members without node_type" and "Earlier tokens remain valid" (use the in-memory payloads of the design D5 and mutate them one member at a time). Run and see them fail
- [x] A1.2 Extend `contracts/k2/access-token-claims.v1.schema.json` as in D5 (optional `store_id`, `node_type`, `generation`, `cnf`, the `allOf` rules, `additionalProperties: false` kept). Make A1.1 pass and the old `k2-contract.test.ts` still pass
- [x] A1.3 Write failing tests for the six new schemas: valid and invalid examples listed in the spec "Request, response and proof schemas". Create the six schema files (`device-pop-proof`, `device-token-request`, `device-token-response`, `device-credential-issue-request`, `device-credential-issue-response`, `device-credential-revoke-request`), closed, with the patterns and limits of D3, D4, D6. Make the tests pass
- [x] A1.3a Write failing tests for the LAN proof (spec "The LAN proof has a schema and a verifiable example", design D13): valid example, the exchange proof refused by the LAN schema and the reverse, tampered `htu`, `bh` and `ath` refused by the reference verifier. Create `contracts/k2/device-lan-proof.v1.schema.json` and the example. Make them pass
- [x] A1.4 Write the failing test of the RFC 7638 helper `jwkThumbprint(jwk)`: generate two P-256 keys in the test, recompute the expected value in the test from the canonical text `{"crv":"P-256","kty":"EC","x":...,"y":...}` with `crypto.createHash('sha256')`, assert 43 characters, no padding, and that member order in the input object does not change the result. Implement it in `src/issuer/device-credentials.ts` (create the file with only this export for now)
- [x] A1.5 Write `scripts/generate-k2-golden.ts` (npm script `contracts:k2:golden`) per D9: in-memory RSA 2048 keys `k1` (retiring) and `k2` (active), one P-256 device key, the 12 golden tokens at `iat` 1893456000 with the ids of D5, the exchange proof, the LAN proof (D13), all examples, `MANIFEST.json` with the current `git rev-parse HEAD`. The private keys are never written and not logged. Add a unit test of the generator that runs it into a temporary directory and checks the file list and that no file contains `PRIVATE KEY` or a JWK member `d`
- [x] A1.6 Run the generator into `contracts/k2/` and commit the output. Replace `examples/jwks.json`
- [x] A1.7 Write the failing contract tests of the spec: golden claims validate (entries 1 and 2), the reference device verifier over the 12 entries with `verifyAt` as the clock (needs `TokenService` device rules, so write the test with a local helper first and replace it by `TokenService` in A3), every entry fails the user verifier, the retiring key case, one key everywhere (jkt equal in four places), the proof example verifies, the manifest equals the file hashes, the secret scan of the folder. Make them pass (note: the user verifier also refuses store_id, generation and cnf without node_type, so golden entry 10 fails it; reasons in the golden file are: expired, not-yet-valid, bad-signature, unknown-kid, wrong-audience, wrong-issuer, role-node-mismatch, missing-node-type, alg-none, wrong-typ. MANIFEST.providerCommit is the parent of the A1 commit, 8b1f406; the generator unit test runs into a temp dir only; MANIFEST lists the schemas too and keys are relative to contracts/k2/)
- [x] A1.8 Run `npm run check:secrets` and `npm run check:changelog`; both green
- [x] A1.9 Commit A1 alone with message `feat(k2): device credential contract files` and report the commit id to the orchestrator for the tag `k2-device-v1.0.0` (commit 82ce92b9145496ad270c8f682154e930871030ed)

## A2. Tables `device_credential` and `device_proof_seen` (TDD, Docker slot)

- [x] A2.1 Write failing DB tests `src/issuer/device-credential-tables.db.test.ts`: insert as `admin_app_tenant` for the current tenant works; other tenant fails 42501; the CHECK constraints (`node_type`, `status`, `revoke_reason`, `generation >= 1`, `cnf_jkt` length); the partial unique index (one `active` per node); `UNIQUE (tenant_id, node_id, generation)`; `secret_hash` unique; `UPDATE` of any column other than the three allowed fails; no `DELETE`; the platform role has no privilege; `device_proof_seen` primary key, cascade on credential delete (as the migrator), `DELETE` allowed to the tenant role
- [x] A2.2 Write `db/changelog/changes/0019-device-credential.sql` from `db/templates` (forced RLS, policies for `admin_app_tenant` and `admin_migrator`, grants of D2, rollback). Make the A2.1 credential cases pass (decisions: tenant FK has ON DELETE CASCADE like the other tenant tables; jsonb_exists_all instead of the ?& operator because JDBC reads ? as a parameter)
- [x] A2.3 Write `db/changelog/changes/0020-device-proof-seen.sql` the same way. Make the rest of A2.1 pass (decision: composite FK (tenant_id, credential_id) to device_credential (tenant_id, id), so a proof row stays in its credential tenant; extra CHECKs: revocation consistency, secret_hash hex, key members)
- [x] A2.4 Register both tables in `tests/isolation/admin-registry.ts` and extend `tests/db/roles.db.test.ts`; run `npm run test:isolation` and see the harness audit list both tables (also added both tables to TRANSACTIONAL_TABLES of test-support/database/reset-data.ts)
- [x] A2.5 Run the migrate, rollback of both changesets, migrate again (`tests/db/migrations.db.test.ts` extended) and `npm run check:changelog` (numbering gapless)

## A3. Configuration, token service and token confusion (TDD)

- [x] A3.1 Write failing tests in `src/config/load-config.test.ts`: `DEVICE_ACCESS_TOKEN_TTL_SECONDS` default 600, accepts 300 to 900, refuses 299, 901 and any value above `ACCESS_TOKEN_TTL_SECONDS`; `DEVICE_CREDENTIAL_TTL_SECONDS` default 31,536,000, accepts 86,400 to 63,072,000; `K2_ISSUE_KEY_TENANT_ADMIN` required outside `ADAPTERS=local` with at least 32 characters; `K2_ISSUE_KEY_MFL` optional with the same minimum; no value is printed in an error
- [x] A3.2 Implement the config (`src/config/index.ts`, `AppConfig.device`), `serverless/params.default.yml`, `params.local.yml` (placeholders), `params.dev.yml` (`${ssm:/cc-suit/admin/dev/k2-issue-key-tenant-admin}` and `...-mfl`), and the `api` function environment in `serverless.yml`. Make A3.1 pass (loader reads ADAPTERS directly for the tenant-admin key rule; DEVICE_ACCESS_TOKEN_TTL_SECONDS is also refused when ACCESS_TOKEN_TTL_SECONDS is below the effective value; .env.example, test-app and two db tests got the test key)
- [x] A3.3 Write failing tests in `src/tokens/token-service.test.ts`: `issueDeviceToken` for a terminal and a branch server gives exactly the claims of D5 (compare with the golden payloads field by field, with a fake clock at 1893456000 and the sequential id generator), `exp - iat` equals the device TTL, `nbf` equals `iat`; `verify(token, 'cc-suite')` refuses both device tokens with `TOKEN_INVALID`; the existing cases pass unchanged
- [x] A3.4 Implement `AccessClaims` extension and `issueDeviceToken` in `src/tokens/token-service.ts`, and the refusal of `node_type` in `verify`. Make A3.3 pass. Refactor `issue` so the claim assembly is shared (TokenService option deviceTtlSeconds is optional and issueDeviceToken fails closed without it; compose.ts wiring is left to A4.7)
- [x] A3.5 Replace the helper of A1.7 by `TokenService` (device verification rules, `verifyDeviceToken`) and see the 12-entry contract test pass with the real service; add the "device token on `/tenant/self`, `/tenant/self/entitlements` and a staff route gives 401" route tests

## A4. Issue and revoke (TDD, Docker slot)

- [x] A4.1 Write failing unit tests for `DeviceIssuerAuthenticator` (constant-time compare, callers `tenant-admin` and `mfl-fiscal-config`, MFL absent when unconfigured, a wrong key and a missing header give null) and for the key validator (accepts the example key; refuses `d`, extra members, other `crv`, short `x` and `y`, non-base64url)
- [x] A4.2 Implement both in `src/issuer/device-credentials.ts` (and `src/issuer/device-key.ts` if the file grows past one screen)
- [x] A4.3 Write failing DB tests `src/issuer/device-credentials.db.test.ts` for the scenarios of `device-credential-issuance`: first issue (generation 1, row content, hash only, 365-day expiry), supersede (generation 2, first row `revoked`/`superseded`), generation never reused after revoke, parallel issues for one node (advisory lock; exactly one active at the end), node identity conflict, tenant states (404, 403 suspended, 403 pending), node type per caller, MFL branch server, audit records and their content, no credential text in audit or logs (the scan helper `test-support/audit-scan.ts`)
- [x] A4.4 Implement the issue transaction in `src/issuer/device-credentials.ts` (`withTenant`, `pg_advisory_xact_lock(hashtextextended(node_id::text, 0))`, supersede, insert, `recordAudit`, `newTenantToken`). Make A4.3 pass
- [x] A4.5 Write failing DB tests for revoke: row changed and audited; twice; unknown node; other tenant's node untouched; other node type untouched with 204; no audit for a no-op
- [x] A4.6 Implement revoke. Make A4.5 pass
- [x] A4.7 Write failing route tests (`src/handlers/api.test.ts` style over the real router): 401 without key without opening a connection, 422 shapes, 201 with `Cache-Control: no-store`, 204 revoke. Add the two routes to `src/issuer/device-routes.ts`, register them in `src/app/routes.ts`, wire `DeviceIssuerAuthenticator` in `src/app/deps.ts` and `compose.ts`. Make them pass (done in `src/issuer/device-routes.db.test.ts`; the two issue and revoke `httpApi` events and the count of 25 routes were added in the same commit so that the parity test stays green under the commit hook; the A6.1 and A6.2 work for these two routes is therefore done, `POST /device/v1/tokens` stays for A5.4; `compose.ts` now also passes `deviceTtlSeconds`)

## A5. Proof and exchange (TDD, Docker slot)

- [x] A5.1 Write failing unit tests for the proof verifier (`src/issuer/device-proof.ts`): the golden proof accepted at its `iat`; every defect of the spec "Each defect is refused with the same answer" returns the one internal result `invalid`; `jwk` header ignored (still invalid); `iat` 60 s accepted and 61 s `stale` in both directions; `ath` of another credential refused
- [x] A5.2 Implement the verifier with `crypto.verify('sha256', data, { key: publicJwk, dsaEncoding: 'ieee-p1363' }, signature)` over the stored JWK. Make A5.1 pass
- [x] A5.3 Write failing DB tests `src/issuer/device-token.db.test.ts` for the spec "Exchange a credential and a proof for an access token": success and claims for a terminal and a branch server, the order of checks table (unknown prefix, wrong random part, wrong proof, all identical answers byte for byte including headers), revoked with valid proof, revoked with invalid proof, expired and one second before, tenant suspended and after reinstatement, replay sequential and parallel, pruning of rows older than 300 s, body limits, no secret in captured logs
- [x] A5.4 Implement `POST /device/v1/tokens` in `src/issuer/device-routes.ts` per D6 (steps 1 to 9; `databaseRole: 'tenant'`; signing after commit). Make A5.3 pass (the body limit of 4,096 bytes is checked on the parsed body by its JSON size, because the Lambda adapter has already read it under its 1 MiB limit; the `httpApi` event and the route count of 26 are added in the same commit, so A6.2 only needs the package check)
- [x] A5.5 Write the failing test of the revocation bound (spec "Token in flight (R-6)") with a fake clock and a barrier between the row read and the signing; implement the barrier hook as a test seam in the exchange (a dependency passed in `AppDeps`, no production behaviour). Make it pass and print `exp - t` in the test title (the seam is the optional `AppDeps.beforeDeviceTokenSigning`; exp - t is 602 s with a 2 s barrier delay)
- [x] A5.6 Write the failing key rotation tests (spec "JWKS publication and rotation"): token of `k1` verifies after rotation until `exp`; `retireKeys` does not retire `k1` before `TTL + max-age`; credentials survive two rotations; `examples/jwks.json` moduli are at least 2,048 bits. Make them pass (no new production code expected; if one is needed, record it) (no new production code; the 2,048-bit moduli check already exists in `tests/contracts/k2-device-golden.test.ts`)

## A6. Lambda wiring and parity (TDD)

- [x] A6.1 Write the failing assertion in `src/handlers/serverless-config.test.ts` that the three routes have `httpApi` events (the parity test already fails once the routes exist) (done with A4.7 and A5.4: the test lists all three routes)
- [x] A6.2 Add the three `httpApi` events to `serverless.yml` (`POST /k2/v1/device-credentials`, `POST /k2/v1/device-credentials/revoke`, `POST /device/v1/tokens`); run `npm run print:http-api-events` and compare. Make the parity and wiring guard tests pass (done with A4.7 and A5.4; parity and wiring guard tests pass)
- [x] A6.3 Run `npx serverless package --stage local` with no AWS credentials; exit 0; record the function list and the zip size (2026-12-17: exit 0 without AWS credentials; functions `api` and `k1Relay`; `.serverless/cc-suit-admin.zip` 2,123,606 bytes; the `provider.runtime` validation warning was there before this change)

## A7. Review and update existing unit tests (MANDATORY)

- [x] A7.1 Review every test touched by the token service change, the config, the router table and the schema; names state input and expected result; no test depends on order or on the system clock; no hard-coded secret
- [x] A7.2 Update the tests that count routes, config keys, tables or changesets (`tests/db/migrations.db.test.ts`, `src/app/role-wiring.test.ts`, `src/app/role-wiring.db.test.ts`) only where the count changed for a stated reason

## A8. Run unit tests and verify database state (MANDATORY)

- [x] A8.1 Start the local database (`npm run db:up && npm run db:migrate`) through the Docker slot script when present; capture the pre-test baseline: row counts of every table, `databasechangelog` count (expect +2 after migrate), roles present
- [x] A8.2 Run targeted tests: `npx jest --selectProjects unit src/issuer src/tokens src/config tests/contracts`, then `npx jest --selectProjects db --runInBand src/issuer tests/db tests/isolation`
- [x] A8.3 Run `npm run verify`; record totals, runtime, flaky tests
- [x] A8.4 Verify the post-test state equals the baseline; restore with `npm run db:reset` if not and document it
- [x] A8.5 Write `openspec/changes/pos-device-credential-k2-extension/reports/YYYY-MM-DD-A-step-8-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] A8.6 Mark this group complete only after the tests pass and the report exists

## A9. Manual endpoint testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] A9.1 Start the database and `npm run dev` (harness over the Lambda handler); create a tenant and activate it with the dev tooling; use a generated P-256 key with a one-off Node script that is not committed
- [x] A9.2 With `curl` run: issue (201, `cache-control: no-store`), issue again (generation 2), exchange with a proof from the script (200, decode the token and compare with D5), `GET /.well-known/jwks.json` and verify the token with the script, exchange again with the same proof (401 `DEVICE_CREDENTIAL_INVALID`), revoke (204), exchange with a fresh proof (401 `DEVICE_CREDENTIAL_REVOKED`), issue without key (401), issue with `d` in the key (422 `DEVICE_KEY_REJECTED`), 413 and 422 bodies
- [x] A9.3 Run `npx serverless invoke local -f api --stage local --path events/<sample>.json` for the exchange and the issue (add the two sample events under `events/`); status and body must equal the curl answers
- [x] A9.4 Restore the database (`npm run db:reset` or delete the rows created); stop the harness; confirm the baseline of A8
- [x] A9.5 Record every command and response (credentials and tokens replaced by `<redacted>`) in `reports/YYYY-MM-DD-A-step-9-curl-verification.md`

## A10. E2E testing with Playwright MCP (MANDATORY if applicable)

- [x] A10.1 N/A: this change builds no user interface in this repo. Record the reason in the curl report of A9

## A11. Update technical documentation (MANDATORY)

- [x] A11.1 Update `docs/contracts.md` K2 section (spec "Documentation of the contract") and `docs/api.md` (three routes, errors, examples, the bound)
- [x] A11.2 Update `CLAUDE.md`: terminals call this unit only for the token exchange and the key set; K2 provides device credentials and tokens; new config variables; the `scripts/generate-k2-golden.ts` command
- [x] A11.3 Run `openspec validate pos-device-credential-k2-extension --strict` and fix findings

## A12. Port group A to the deployed line of ADMIN (found 2026-12-17, before the first deploy)

The group A above was built and verified on `factory/027c-wave0-platform-identity`, which is 11 commits ahead of and 38 behind
`origin/qa`, the line that deploys. The deployed line moved the backend to `backend/` and the data access to Sequelize models in
`layers/database` (`withTenant(deps.tenantDb, ...)`, `TransactionUnit`, `tx.models.<x>Model`), so the 11 commits do not apply as they
are (`git apply --3way` of the whole diff is refused: `backend/src/db/tenant-transaction.db.test.ts` no longer exists). The patches of
the 11 commits, split into backend and docs, are in the scratchpad of the session; the clean target is the worktree
`.factory-worktrees/e1-k2-device/CC_SUIT_ADMIN`, branch `feature/admin-device-credential-k2`, on `origin/qa` (4fcda43).

- [x] A12.1 Apply the contract files (`backend/contracts/k2/**`), the Liquibase changesets `0019` and `0020` (check the next free number on `origin/qa`), the config, `device-key.ts`, `device-proof.ts`, the token service change and `src/issuer/secrets` users as they are; they use no data access (the changesets are `0024` and `0025`: `0019` and `0020` were taken on the deployed line)
- [x] A12.2 Add the Sequelize models `DeviceCredentialModel` and `DeviceProofSeenModel` to `layers/database` (tenant models, register them in `ServiceModel`, rebuild the layer), with the column grants and the forced row level security unchanged (decision: no Sequelize models. The three services use `tx.query` of the `TransactionUnit`, which the layer offers for statements a model cannot express: the advisory lock per node, the conditional supersede and the replay insert; the lint rule accepts it. Models can replace it later without changing the answers)
- [x] A12.3 Port `issueDeviceCredential`, `revokeDeviceCredential` and `exchangeDeviceCredential` from `withTenant(deps.tenantPool, ...)` and raw SQL to `withTenant(deps.tenantDb, ...)`, the models and `tx.advisoryLock`; keep the order of the checks, the audit records and the answers byte for byte
- [x] A12.4 Port the database tests (`device-credentials.db.test.ts`, `device-routes.db.test.ts`, `device-token.db.test.ts`, `device-credential-tables.db.test.ts`) to the test support of the deployed line; the 25, 14, 24 and table scenarios must pass again, with the mutation checks of the A8 report
- [x] A12.5 Apply the docs patch (`docs/api.md`, `docs/contracts.md`, `CLAUDE.md`) and the sample events, update the route count tests, run `npm run verify` and the packaging check (the bootstrap build now generates `k2-issue-key-tenant-admin` as a fifth secret and `params.qa.yml` reads it; the route count of the deployed line is 34)
- [x] A12.6 Repeat the curl run of A9 and the T8 second run against this build; write `reports/YYYY-MM-DD-A-step-12-port-to-qa-line.md` and tag `k2-device-v1.0.0` on the commit that holds the contract files of the deployed line (the tag `k2-device-v1.0.0` is already on the remote and its 25 contract files are byte for byte the ones of the ported branch, so it is not moved)

## Part T: CC_SUIT_TENANT_ADMIN

## T0. Setup, create feature branch (MANDATORY - FIRST STEP)

- [x] T0.1 In `../CC_SUIT_TENANT_ADMIN` use the factory branch `factory/027-0C` (no second branch) (the branch is `feature/tenantadmin-device-credential-k2` in the worktree `.factory-worktrees/e1-k2-device`, on the deployed line `origin/qa`; `factory/027-0C` does not exist and the `027c` worktree is on the old layout: see design D10)
- [x] T0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green. Record the baseline counts (recorded in the T7 report: the baseline of the new worktree is the state after `db:reset`)
- [x] T0.3 List every use of the dev credential for the removal task: `grep -rn "DEVICE_CREDENTIAL_DEV_KEY\|DevDeviceCredential\|DevCredentialIssuer\|keyThumbprintOf\|deviceCredentialDevKey"` (expect the files named in design D10) and record them (the files were found in the old layout and again in `backend/`; the grep after T5 returns no match outside this change's documents)

## T1. Port and adapter tests against the examples (can start before A1 is merged)

- [x] T1.1 Write failing tests for the port change (`src/ports/terminal-ports.ts`): `IssuedCredential.generation`, `IssueCredentialRequest` without `generation`; update `src/terminals/enrolment/exchange.db.test.ts` and the terminal fakes (`test-support/fakes/terminal-fakes.ts`) so the fake issuer assigns generations like ADMIN (max + 1); see them fail
- [x] T1.2 Write failing adapter tests `src/adapters/admin-device-credential-issuer.test.ts` with a local HTTP stub that answers per design D4: request shape and `x-service-key`, 201 mapping, 422 `DEVICE_KEY_REJECTED` to `DeviceKeyRejectedError`, non-JSON key text with no call, timeout, 5xx, 401, 403, 409, malformed body (all plain errors), revoke body and 204, no logging of bodies (log capture), https only unless `ADAPTERS=local`

## T2. Copy the K2 fixtures (after A1)

- [x] T2.1 Copy `../CC_SUIT_ADMIN/contracts/k2/` (all files except the generator) to `contracts/consumed/k2/` at the commit tagged `k2-device-v1.0.0`; write its `MANIFEST.json` with the ADMIN commit; never edit a copied file (at `backend/contracts/consumed/k2/`, tag `k2-device-v1.0.0` = commit 82ce92b of ADMIN)
- [x] T2.2 Write `tests/contracts/provider-k2-fixtures.test.ts` for the scenarios "Consumer copy matches without the sibling" and "matches the sibling" (`CC_SUIT_ADMIN_CONTRACTS`, `CONTRACTS_REQUIRED=1`), plus the secret scan. Make it pass
- [x] T2.3 Run `npm run check:secrets`; green

## T3. Issuer adapter and enrolment exchange (TDD, Docker slot)

- [x] T3.1 Implement the port change and `src/adapters/admin-device-credential-issuer.ts` over `bounded-http` (`ADMIN_ISSUER_URL`, `ADMIN_DEVICE_ISSUE_KEY`, `ISSUER_TIMEOUT_MS`); config and `.env.example`, `serverless.yml`, `serverless/params.*.yml` (`${ssm:}` only in non-local stages), `loadConfig` tests for the two variables. Make T1.2 pass (the two values come from SSM for a customer stack and from `serverless/params.*.yml` otherwise)
- [x] T3.2 Update `src/terminals/enrolment/exchange.ts` to store `issued.generation` and revoke with it on every failure path (the `onIssued` callback and the outer catch); update `reissue-pin.ts` and `retire-terminal.ts` only if the types force it. Make T1.1 and the existing `exchange.db.test.ts`, `orphan-credential.db.test.ts`, `reissue-pin.db.test.ts`, `retire-terminal.db.test.ts` pass
- [x] T3.3 Add the failing-then-passing DB tests of the spec scenarios "Enrolment gets a real credential", "Key refused by the issuer", "Issuer down", "Failure after the issue", "Reissue and retire revoke", with the issuer stubbed at the HTTP level (not the in-memory fake) in at least the first and the last (`src/terminals/enrolment/admin-issuer.db.test.ts`, ADMIN stubbed at the HTTP level)
- [x] T3.4 Check `src/terminals/enrolment/enrolment-body.ts` still accepts the JSON text of a JWK in `device_public_key` within its 4,096-character limit and its whitespace rule (`/\s{2,}/`); a compact JWK must pass. Add the test with the example key

## T4. K9 verifier and token confusion (TDD, Docker slot for the ingest tests)

- [x] T4.1 Write failing tests: `K2DeviceCredentialVerifier` over the 12 golden tokens and the golden JWKS (spec "Golden tokens"), the former HMAC form refused, the user verifier refusing the golden device tokens (`verify-tenant-token.test.ts`), the user tokens refused by the device verifier (`src/adapters/k2-device-credential-verifier.test.ts` and `src/fleet/k2-device-token.db.test.ts`)
- [x] T4.2 Change `DeviceCredentialVerifier.verify` to return a promise (`src/fleet-contract/ports.ts`), add `verifyDeviceToken` to `KeySetTokenVerifier` (`src/auth/verify-tenant-token.ts`) and the refusal of `node_type` in `verify`, write `K2DeviceCredentialVerifier`, await it in `src/fleet/wire.ts` (`processHeartbeat`, `processBatch` relay and entries, `handleHeartbeatFrame`), update `src/fleet/fleet-types.ts` and `test-support/k9/credentials.ts` (the fake authority signs RS256 device tokens of the contract shape). Make T4.1 pass (the asynchronous port is `AsyncDeviceCredentialVerifier` of this unit; the shared K9 port is untouched: design D10)
- [x] T4.3 Write failing DB tests in `src/fleet/ingest-routes.db.test.ts` and `k9-conformance.db.test.ts`: heartbeat accepted with a golden-shaped token; stale generation refused at once; batch with an expired entry token, a branch-server entry token (`CREDENTIAL_MISMATCH`), a terminal relay token (whole batch refused); socket frame after expiry; console route `GET /v1/stores` and `GET /v1/fleet/stores` with a device token give 401. Make them pass
- [x] T4.4 Confirm `src/fleet/ingest.ts` `identityProblem` keeps the generation check and accepts the new `cnf` string (the `jkt`); change only its types if needed (no change needed: `identityProblem` keeps the generation check and accepts the string `cnf`)

## T5. Remove the development credential and add the local stand-in

- [x] T5.1 Write `test-support/k2/local-device-authority.ts` (implements the issuer port, signs the D5 claims with an in-memory RSA key, writes the `KEYSET_FILE` for the local stage) with its own tests (payload validates against the copied schema; the K9 verifier accepts it; generations increase; revoke is idempotent) (built as `src/dev/dev-device-authority.ts`: design D10)
- [x] T5.2 Delete `src/adapters/dev-credential-issuer.ts`, `src/adapters/dev-device-credential.ts` and their tests, remove `DEVICE_CREDENTIAL_DEV_KEY` and `deviceCredentialDevKey` from config, `compose.ts`, `serverless.yml`, params, `.env.example`, `docs/dev-environment.md`; compose the stand-in under `ADAPTERS=local` and the HTTP adapter and K2 verifier otherwise
- [x] T5.3 Make the smallest edit to `test-support/k9-http/http-driver.ts`, `web/playwright.config.ts`, `web/e2e/fleet.spec.ts` and `web/e2e/zz-resilience.spec.ts` so they obtain tokens from the stand-in (OQ-E1-8). Run the grep of T0.3 again: only the line of `docs/security-pin.md` allowed (the e2e files are under `frontend/`; the Playwright run itself is T9)

## T6. Review and update existing unit tests (MANDATORY)

- [x] T6.1 Review every test touched by the port change, the async verifier and the removal; names state input and expected result; no test depends on order; no hard-coded secret
- [x] T6.2 Update the K9 and terminal tests that built dev credentials (`fleet-adapters.test.ts`, `terminal-adapters.test.ts`, `serverless-config.test.ts`, `runtime.db.test.ts`) only where the credential shape or the variable changed

## T7. Run unit tests and verify database state (MANDATORY)

- [x] T7.1 Start the local database and capture the pre-test baseline: row counts of every table, `databasechangelog` count (no change expected), roles present
- [x] T7.2 Run targeted tests: `npx jest --selectProjects unit src/adapters src/auth src/fleet-contract tests/contracts`, then `npx jest --selectProjects db --runInBand src/terminals src/fleet`
- [x] T7.3 Run `npm run verify`; record totals, runtime and flaky tests
- [x] T7.4 Verify the post-test state equals the baseline; restore with `npm run db:reset` if not and document it
- [x] T7.5 Write `reports/YYYY-MM-DD-T-step-7-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] T7.6 Mark this group complete only after the tests pass and the report exists

## T8. Manual endpoint testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] T8.1 Start the database and `npm run dev` with `ADAPTERS=local` (stand-in issuer) and, in a second run, against the ADMIN dev server of group A9 (`ADMIN_ISSUER_URL=http://127.0.0.1:<port>`); create a store and a terminal
- [x] T8.2 With `curl`: `POST /device/v1/enrolments` with the PIN and a compact JWK (201, credential present, generation 1); the PIN again (401 `ENROLMENT_REJECTED`); reissue the PIN and enrol again (generation 2); exchange the credential at ADMIN for a token (second run); `POST /k9/v1/heartbeats` with the token (202), with the expired or old-generation token (401), with a user token (401); `GET /v1/stores` with the device token (401)
- [x] T8.3 Stop ADMIN and repeat an enrolment: 503 `ISSUER_UNAVAILABLE` and the PIN still valid when ADMIN is back
- [x] T8.4 Restore the database state; stop the harness; confirm the baseline of T7
- [x] T8.5 Record commands and responses with credentials and tokens redacted in `reports/YYYY-MM-DD-T-step-8-curl-verification.md`

## T9. E2E testing with Playwright MCP (MANDATORY if applicable)

- [x] T9.1 Start the backend (`ADAPTERS=local`) and the console; run the existing `web/e2e/fleet.spec.ts` and `zz-resilience.spec.ts` with Playwright MCP, with no traces that contain credentials; they must pass with the stand-in. Record the run in `reports/YYYY-MM-DD-T-step-9-playwright.md`

## T10. Update technical documentation (MANDATORY)

- [x] T10.1 Update `docs/security-pin.md` (the residual-risk line "Proof of possession ... is Phase 2" becomes the K2 model; the credential is issued by ADMIN; one line recording the removal of the dev credential), `docs/contracts.md` (K9 authentication: device access token, claims, the stale generation rule, batch entries and the token lifetime), `docs/dev-environment.md` (stand-in, new variables)
- [x] T10.2 Update `CLAUDE.md`: no dev credential; the two ADMIN variables; where the fixtures are and how to refresh them
- [x] T10.3 Run `openspec validate pos-device-credential-k2-extension --strict`

## Part M: CC_SUIT_MAESTRA

## M0. Setup, create feature branch (MANDATORY - FIRST STEP)

- [ ] M0.1 In `../CC_SUIT_MAESTRA` use the factory branch `factory/027-0C` (no second branch)
- [ ] M0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green. Record the baseline counts
- [ ] M0.3 Record which files sign terminal or branch roles today (`src/http/feed/snapshot.db.test.ts`, `test-support/feed-api.ts`) and the current tests of `src/auth/token-verifier.test.ts`

## M1. Verifier tests against the examples (can start before A1 is merged)

- [ ] M1.1 Write failing tests in `src/auth/token-verifier.test.ts` using the `TestIssuer` extended with `node_type`, `generation`, `cnf`, `scopes`: role and node type must agree (4 cases of the spec), `node_type` without `store_id`, valid terminal and branch tokens give the principal with `storeId`, `generation` and `cnf` ignored, unknown extra claims ignored. See them fail
- [ ] M1.2 Extend `test-support/k2/test-issuer.ts` (`TestClaims`, helper `signDeviceToken({ nodeType, storeId, ... })` producing the D5 claims) so M1.1 compiles. Update `src/http/feed/snapshot.db.test.ts` and `test-support/feed-api.ts` to the helper (they are the only two signers of terminal roles)

## M2. Copy the K2 fixtures (after A1)

- [ ] M2.1 Copy `../CC_SUIT_ADMIN/contracts/k2/` (all files except the generator) to `contracts/consumed/k2/`, with its `MANIFEST.json` naming the ADMIN commit tagged `k2-device-v1.0.0`; add a row to `contracts/consumed/README.md`
- [ ] M2.2 Write `tests/contracts/provider-k2-fixtures.test.ts` (manifest hashes, examples against copied schemas, sibling comparison with `CC_SUIT_ADMIN_CONTRACTS`, `CONTRACTS_REQUIRED=1`, secret scan). Make it pass
- [ ] M2.3 Add `tests/contracts/k2-golden-tokens.test.ts`: the 12 golden tokens through the real `TokenVerifier` with `JwksKeySet` over the golden JWKS and each entry's `verifyAt` clock (spec "Golden tokens" of the MAESTRA requirement) and the rotation case (kid `k1` then `k2`). See it fail on the entries 9 and 10, which the verifier still accepts

## M3. Verifier change (TDD)

- [ ] M3.1 Implement the rules of D11 in `src/auth/token-verifier.ts` (node type enum, role agreement, `store_id` required with `node_type`, `generation` and `cnf` unread). Make M1.1 and M2.3 pass; the old tests pass unchanged
- [ ] M3.2 Write failing then passing feed tests: golden terminal token on `GET /v1/stores/{storeId}/changes` for its store (200) and another store (403); golden branch-server token on `snapshot` and `feed/head`; a user token with role `terminal` and no `node_type` (401)
- [ ] M3.3 Check that no other code path reads `roles` containing `terminal` or `branch-relay` without the verifier (`grep`); record the result

## M4. Review and update existing unit tests (MANDATORY)

- [ ] M4.1 Review every test touched by the verifier and the test issuer; names state input and expected result; no order dependence; no hard-coded secret
- [ ] M4.2 Update tests that count contract files or consumed fields only if a count changed for a stated reason (`tests/contracts/consumer-driven.test.ts`)

## M5. Run unit tests and verify database state (MANDATORY)

- [ ] M5.1 Start the local database and capture the baseline: row counts of every table, `databasechangelog` count (no change expected), roles present
- [ ] M5.2 Run targeted tests: `npx jest --selectProjects unit src/auth tests/contracts`, then `npx jest --selectProjects db --runInBand src/http/feed`
- [ ] M5.3 Run `npm run verify`; record totals, runtime and flaky tests
- [ ] M5.4 Verify the post-test state equals the baseline; restore if not and document it
- [ ] M5.5 Write `reports/YYYY-MM-DD-M-step-5-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] M5.6 Mark this group complete only after the tests pass and the report exists

## M6. Manual endpoint testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] M6.1 Start the database and the dev server with a local static server publishing the key set of a throwaway `TestIssuer` (`K2_JWKS_URL`, `K2_ISSUER=cc-suit-admin`); sign the tokens of M6.2 with a one-off script that uses `test-support/k2/test-issuer.ts` and the D5 claims (the golden tokens expire in 2030 relative to their `verifyAt` and are not used against a running server); the script is not committed
- [ ] M6.2 With `curl`: the feed `snapshot`, `changes` and `feed/head` with a terminal token for its store (200), another store (403), a role-mismatch token (401), a user token with a device role and no `node_type` (401)
- [ ] M6.3 Restore the database state and confirm the baseline of M5
- [ ] M6.4 Record commands and responses with tokens redacted in `reports/YYYY-MM-DD-M-step-6-curl-verification.md`

## M7. E2E testing with Playwright MCP (MANDATORY if applicable)

- [ ] M7.1 N/A: no user interface is changed. Record the reason in the curl report of M6. If `web/e2e` uses terminal tokens, run it and record the result (the fake issuer is updated in M1.2)

## M8. Update technical documentation (MANDATORY)

- [ ] M8.1 Update `docs/dev-environment.md` (token claims of device tokens, issuer modes) and `contracts/consumed/README.md`; update `CLAUDE.md` if it lists the K2 claims the master reads
- [ ] M8.2 Run `openspec validate pos-device-credential-k2-extension --strict`

## X0. Cross-repo record and validation (after groups A, T and M)

- [ ] X0.1 Run the three-repo check with siblings side by side: in ADMIN, TENANT_ADMIN and MAESTRA `CONTRACTS_REQUIRED=1 CC_SUIT_ADMIN_CONTRACTS=../CC_SUIT_ADMIN/contracts/k2 npm run verify` green
- [ ] X0.2 End-to-end through the three real units on one machine (one Postgres container per repo, two Docker slots at most): ADMIN issues for a terminal enrolled in TENANT_ADMIN; the terminal-side script exchanges and sends a K9 heartbeat (202) and pulls the K4 feed from MAESTRA (200); the credential is revoked by a PIN reissue; the exchange fails; the old token still works until `exp` at the master and fails at once at K9; record times in `reports/YYYY-MM-DD-summary.md`
- [ ] X0.3 Run `bash scripts/check-shared-drift.sh` in the three repos and confirm exit 0 (no shared file edited)
- [ ] X0.4 Write `reports/YYYY-MM-DD-summary.md`: per repo the test totals, the routes added, the measured revocation bound against the stated 600 s, the files copied (hashes), the additions to the owned paths that were used (design D12), and the answers to OQ-E1-1 to OQ-E1-10
- [ ] X0.5 Hand the tag request `k2-device-v1.0.0` (A1 commit) and the list of open questions with the defaults used to the orchestrator; the copies to `CC_SUIT_POS/vendor` and `CC_SUIT_MFL` are made by the orchestrator, not by this change
- [ ] X0.6 Run `openspec validate pos-device-credential-k2-extension --strict` and `openspec validate --strict` for every `pos-*` change and record the output
