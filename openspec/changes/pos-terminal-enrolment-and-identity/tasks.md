# Tasks: POS terminal enrolment and identity (P04)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L1, wave 1. Reports go to `openspec/changes/pos-terminal-enrolment-and-identity/reports/` of the specs workspace.
No Docker. Terminal tests use Vitest through `ng test`; `pos-core` and `store-sqlite` tests use Jest with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. No real network: every HTTP call goes to an injected stub. The PIN, the credential string and tokens never appear in a log, a trace or a committed fixture (the golden credential is the one of the E1 example).
SQLite tables: Liquibase does not apply; the migration runner and the conformance block of E4 are the equivalent. The credential row holds one tenant's data (D6).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L1 that the factory worktree provides; outside the factory create `feature/pos-terminal-enrolment-and-identity` from the wave 1 base. Do not create a second branch (worktree branch factory/027-L1)
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change (verify:fast run at the end of S4 with `VENDOR_SIBLINGS_DIR` set: typecheck, lint, secrets, vendor, vectors, key deps, shared drift, ownership and i18n green; root unit tests 641 of 641; the pos-core suite then stops on the 3 frozen-input tests of P01 task 6.3 that need `contracts/k5/sale-body-expectation.json` (not in the lane base), so `terminal:test` was not reached by the chain. Not a pre-change baseline: the baseline run of S1 is recorded in pos-terminal-sale-domain 0.2)
- [x] 0.3 Check the frozen inputs: E4 ports, `jwkThumbprint`, `KeyStorePort.getPublicKey` and `deleteKey`, `HttpPort`, `LocalStore.wipe` and the 9-line `src/adapter/repositories.ts` exist; `vendor/k2/contracts/k2/examples/device-token-request.json` and `device-lan-proof.json` exist and `vendor/k2/PENDING` does not (if the copy of amendment A-20 is missing, stop and report; do not skip fixture tests and do not create `vendor/k2`); `../CC_SUIT_TENANT_ADMIN/docs/api.md` still lists `POST /device/v1/enrolments` (E4 ports, `jwkThumbprint`, `getPublicKey`/`deleteKey`, `HttpPort`, `LocalStore.wipe` and the 25-line `src/adapter/repositories.ts` exist; `vendor/k2` has the examples and no `PENDING`; `../CC_SUIT_TENANT_ADMIN/docs/api.md` line 87 lists `POST /device/v1/enrolments`, but its 201 answer text (line 116) still lists five members: the three of amendment A-11 (`generation`, `credential_id`, `expires_at`) are not in the TENANT_ADMIN documentation yet (finding for the orchestrator, this change follows the register))

## 1. Pure helpers (`pos-core/src/identity`)

- [x] 1.1 Write failing tests for `normalisePin` (3 accepted forms, 6 refused forms); implement `pin.ts`; make pass (identity/pin.ts, pure.test.ts (3 accepted, 7 refused forms; the error never echoes the text))
- [x] 1.1a Write failing type tests for `FetchLike` (global `fetch` and the `HttpPort` fake's `fetch` assign to it, and it assigns to `HttpPort['fetch']`); declare `export type FetchLike = HttpPort['fetch']` in `identity` (type-only import from `@cc-suit/device-ports`); make pass (identity/fetch-like.ts; the type test is in pure.test.ts)
- [x] 1.2 Write failing tests for base64url, `signingInput`, compact JWS assembly and the P1363 length check (64 bytes), SHA-256 of bytes, the empty-body hash `47DEQpj8HBSa-_TImW-5JCeuQeRkm5NMpJWZG3hSuFU`; implement `jws.ts`; make pass (identity/jws.ts (base64url, utf8, `signingInput`, `signCompact` with the 64-byte check, `sha256Base64Url`, `readPayloadUnverified`); the empty-body hash is asserted)
- [x] 1.3 Write failing tests for `TerminalConfig` and `loadTerminalConfig` (amendment A-27: exactly the members `masterBaseUrl`, `adminBaseUrl`, `tenantAdminBaseUrl`, `branchServerBaseUrl` or null, `cloudSyncBaseUrl`, `gatewayUrl`, `fiscal.{local,standby,cloud}` each a URL or null, stored under `cc-suit.terminal-config`; https required, loopback http allowed, relative URL refused, `user:pass@` refused, each rule run for every one of the nine address members; `CONFIG_MEMBER_MISSING`, `CONFIG_MEMBER_UNKNOWN`, no `lanServerPin` member; development defaults only in a development build); implement `config.ts`; make pass (identity/config.ts, config.test.ts (every URL rule runs for all nine members, `CONFIG_*` codes, development defaults only when nothing is stored in a development build; a stored object is never completed with defaults))
- [x] 1.4 Write failing tests for `evaluateLease` (boundaries 0, 518,399, 518,400, 604,799, 604,800; 504,800 remaining; just enrolled 601,200; clock behind) and `canStartSale`; implement `lease.ts`; make pass (identity/lease.ts, lease.test.ts (boundaries 0, 518,399, 518,400, 604,799, 604,800))
- [x] 1.5 Write failing tests for `credentialStatus` (2,592,001 / 2,592,000 / 0 / null) and the configuration validation of lease numbers; make pass (`credentialStatus` (2,592,001 OK, 2,592,000 EXPIRING, 0 EXPIRED, null OK) and `validateLeaseConfig` in lease.ts)

## 2. Device auth (specs/device-auth-tokens-and-proofs)

- [x] 2.1 Build the stub issuer for tests (`tests/support/stub-issuer.ts`: verifies the proof with WebCrypto against the stored public key, answers per script, records requests) (identity/stub-issuer.test-support.ts (lives beside the code because the Jest unit project matches only `src`, `tests` and `test-support`; verifies the proof with WebCrypto, answers per script, records requests))
- [x] 2.2 Write failing tests for the exchange proof (fixture header and payload equal, 64-byte signature verifies, closed body, no `jwk` or `kid` in the header); implement `device-auth.ts` exchange; make pass (device-auth.ts; the golden test compares header and payload with `device-pop-proof.json` and the first two segments with the compact proof of `device-token-request.json` byte for byte; the signature is checked against the generated device key (the fixture private key is not published), and the fixture proof itself is verified with the same routine against `device-public-key.json`)
- [x] 2.3 Write failing tests for refresh at 80 percent (479 s no request, 481 s one request), 60 s floor, single flight with 50 callers, memory-only token (storage and log scan); implement the cache; make pass (device-auth.test.ts (479 s no request, 481 s one; floor of 60 s; 50 calls one exchange; token held in memory only))
- [x] 2.4 Write failing tests for the failure classes (all rows of the spec, the clock correction with one immediate retry, `CLOCK_WRONG`, terminal classes stop retrying, uniform invalid message) the backoff ceilings (the ten values of `fullJitterDelayMs` with `RETRY_POLICY`: 1,000 to 300,000) and the static test that `fullJitterDelayMs` and `RETRY_POLICY` are imported from `@cc-suit/sync-core` and defined nowhere in `identity` (amendment A-25); implement; make pass (all failure rows, clock correction, `CLOCK_WRONG`, terminal classes stop until `warmUp`, uniform invalid, ten ceilings 1,000 to 300,000 with the random source at its maximum, static test of the shared backoff. Decisions: other 5xx are `TRANSIENT`, `DEFECT` also backs off, a `Retry-After` is honoured but capped at `RETRY_POLICY.capMs`, a token that has not expired keeps serving while a refresh fails transiently)
- [x] 2.5 Write failing tests for the key binding check (`KEY_MISMATCH` when `cnf.jkt` differs; a token with another `generation` leaves the record unchanged and `DeviceAuth` never calls `credentials.put`); implement; make pass (`KEY_MISMATCH` (also for a token with no `cnf`), generation untouched and `put` never called)
- [x] 2.6 Write failing tests for `lanHeaders` (golden LAN proof, empty body hash, per-request `htu` and `jti`, grace at 3,600 s and at 86,401 s, no token available) and `cloudHeaders`; implement; make pass (golden LAN proof (header and payload equal, first two segments equal to the fixture), empty body hash, per-request `htu` and `jti`, grace at 3,600 s and 86,401 s (only for `TRANSIENT` and `CLOCK_WRONG`: a revoked credential never uses the last token), no token)
- [x] 2.7 Write failing tests for `authorizer` against the replica transport of P03 (read the type from `@cc-suit/replica-client` only if it exists at the wave base; otherwise test against a local structural copy of the `authorize` hook type and note it in the report); implement; make pass (`@cc-suit/replica-client` has no transport at the wave 1 base, so the test uses a structural copy of the `authorize` hook type, as the task allows; to be re-pointed when P03 lands)
- [x] 2.8 Write the failing spy-logger test (no token, proof, credential, PIN or key text in any call or error) and make pass (console spies and record scan; error objects hold codes only)

## 3. Enrolment flow (specs/terminal-enrolment-flow)

- [x] 3.1 Write failing tests for the request (shape, no `Authorization`, JWK member order, `expected_store_id`, fresh alias pattern, key store unavailable sends nothing); implement `enrol.ts` up to the request; make pass (identity/enrol.ts, enrol.test.ts; `enrolTerminal` takes the store only (the record is read through `store.repositories.deviceCredential` and written through `store.transaction`))
- [x] 3.1a Write failing tests that every failed attempt (401, 429, 503, malformed 201, answer for another tenant, save fails three times) calls `deleteKey` once with that attempt's alias and that a `KEY_STORE_UNAVAILABLE` from the delete does not change the outcome; implement the cleanup in one `finally`-style helper; make pass (cleanup in one `finally`; the delete failure is swallowed)
- [x] 3.2 Write failing tests for the answer handling (golden record with `generation`, `credential_id` and `expires_at` stored as sent, answer missing any of the three, malformed answer, tenant prefix mismatch, write fails once, write fails three times with the `notSaved` message and no secret in the error); implement; make pass (`parseEnrolmentAnswer` checks all eight fields; write retried 3 times with an injected delay of 500 ms)
- [x] 3.3 Write failing tests for the refusals (same text for three 401 causes, 429 with `Retry-After: 59`, network failure, 15,000 ms timeout); implement; make pass (uniform 401 result, `retryAfterSeconds` from `Retry-After`, 15,000 ms timeout (fake timers))
- [x] 3.4 Write failing tests for `ALREADY_ENROLLED`, `TENANT_CHANGE_REFUSED` (record byte-equal) and the same-terminal replacement without clearing the replica and with `deleteKey` of the previous alias; implement; make pass (`ALREADY_ENROLLED`, `TENANT_CHANGE_REFUSED` (record byte-equal), same-terminal replacement keeps the replica and deletes the previous key)
- [x] 3.4a Write failing tests for the move path (`moveToNewTenant`: order `wipe({allowUnsynced: false})`, `deleteKey`, `createSigningKey`, POST; unsent sale gives `UNSYNCED_DATA` with no request, no `deleteKey` and nothing changed; a quarantined entry also blocks; 503 after the wipe leaves a blank terminal that can enrol again; `wipe` is never called with `allowUnsynced` true); implement; make pass (move path: wipe, deleteKey, createSigningKey, POST, in that order; unsent and quarantined entries refuse; 503 after the wipe leaves a blank terminal; `allowUnsynced` true appears nowhere)
- [x] 3.5 Write the failing static test: only `enrolTerminal` calls `credentials.put`; make pass (static test in enrol.test.ts)

## 4. SQLite credential repository (specs/device-credential-store)

- [ ] 4.1 Write `identity/600-device-credential.sql` and the failing tests (constraints through a raw connection, one row, clear, restart, range check)
- [ ] 4.2 Run the `device-credential` conformance block against the SQLite store; implement `device-credential.sqlite.ts`; make pass
- [ ] 4.3 Write the test that `git diff` of `packages/store-sqlite/src/adapter/repositories.ts` is empty and that the SQLite store returns the real repository from `repositories.deviceCredential` (the stub of E4 was replaced in place; amendment A-10, no wiring edit)

## 4b. LAN key registration (specs/lan-key-registration)

- [ ] 4b.1 Write failing tests for `registerLanKey` (request shape with the body `{devicePublicKey}` and its hash in the proof, key read with `getPublicKey`, a null or mismatching key gives `LAN_KEY_DEFECT` with no request, repeat is fine, branch server down gives `LAN_KEY_PENDING` and enrolment still succeeds, 422 gives `LAN_KEY_DEFECT` without a loop, no branch server gives `NOT_APPLICABLE`); implement `lan.ts` (no secret is written by `enrolTerminal`); make pass
- [ ] 4b.2 Write failing tests for `recoverLanAuth` (stale clock plus unknown key recovers, 60 s throttle, 20 callers make 1 exchange and 1 registration, revoked credential makes no registration); implement; make pass
- [ ] 4b.2a Write the failing static and type tests of the single-owner rule (the public surface list of design D1, structural ports assignable, `k2-device-lan-pop+jwt` and `X-Device-Proof` appear only in `identity` and test fixtures); make pass
- [ ] 4b.3 Write failing tests for `createLanFetch` (retry once with a new `jti`, second 401 returned without a third request, 403 and 500 not repeated; option `recoverOn401` default `true`: with `false` a 401 is returned after 1 request and `recoverLanAuth` is never called); implement; make pass
- [ ] 4b.3a Write the failing test that `deviceKeyAlias` read from `DeviceCredentialRecord` equals the alias given to `createSigningKey` and that `identity` exports no other alias accessor; make pass
- [ ] 4b.4 Read `pos-branch-server-sync-relay` D4 and E1 D13 item 6 again; if the route or the body member name (`devicePublicKey`) changed, update this change first (AGENTS.md section 7); report that P15 D4 still says `publicKey` if it does

## 5. Terminal feature

- [ ] 5.1 Write failing Vitest tests for `EnrolmentGateComponent` (three starts never show the PIN field, unenrolled shows the page with focus, store error with retry, back button)
- [ ] 5.2 Implement the gate, `enrolment.routes.ts` and `device-auth.token.ts`; make pass (the `''` to `enrolment` redirect in `app.routes.ts` is E3's, amendment A-22: do not edit that file)
- [ ] 5.3 Write failing Vitest tests for the page (keyboard-only submit, double Enter sends once, 10 digits mask forms, advanced section collapsed, the nine address fields write exactly the `cc-suit.terminal-config` members and reject an `http` non-loopback, relative or `user:pass@` URL per member, empty optional fields stored as null, pin format errors, loading, disabled submit, countdown, uniform refusal, retry on network failure, PIN cleared, `autocomplete` attributes)
- [ ] 5.3a Write failing Vitest tests for the "enrol this terminal into another tenant" action (confirmation names the loss of local data, runs the move path, shows the `UNSYNCED_DATA` message with no way to force, keyboard reachable, loading and disabled states); make pass with the implementation of 5.4
- [ ] 5.4 Implement the page and the `enrolment.*` strings in both catalogues (only the key `enrolment`); run `npm run check:i18n`; make pass
- [ ] 5.5 Write failing tests for the expiry banner and the lease message key (`enrolment.lease.expired`) and implement them through a `STATUS_SLOT` provider of this feature; make pass
- [ ] 5.6 Write the provider wiring in `enrolment.providers.ts`: `DEVICE_AUTH` from the E4 tokens (`KEY_STORE_PORT`, `CLOCK_PORT`, `SECURE_RANDOM_PORT`, `LOCAL_STORE`) and the token `HTTP_FETCH` (type `FetchLike`, declared in `device-auth.token.ts`) bound to the global `fetch` (E4 defines no injection token for `HttpPort`, so this provider is the consumer's); test that the root injector resolves it with fakes
- [ ] 5.7 Run `npm run terminal:build` and `check:terminal-build`; confirm no cost module and no test-signer module in the bundle and no `node:` import in `pos-core/src/identity`

## 6. Mutation spot checks

- [ ] 6.1 By hand: accept 9 digits, drop the tenant check on re-enrolment, refresh at 100 percent, drop `ath` from the proof, send the access token twice; the suite fails each time; restore

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [ ] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run targeted tests: `npm run test:unit --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.4 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.5 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.6 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 8.7 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [ ] 8.8 Create `openspec/changes/pos-terminal-enrolment-and-identity/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [ ] 8.9 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 9.1 Run against the TENANT_ADMIN dev stack if it is running in a Docker slot (port 3209): `curl -i -X POST http://127.0.0.1:3209/device/v1/enrolments -H 'Content-Type: application/json' -d '{"pin":"0000000000","device_public_key":"{}"}'` and record that a wrong PIN answers 401 `ENROLMENT_REJECTED` (no PIN of a real terminal is used and none is written in the report); if the stack is not running, record N/A with that reason

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `apps/terminal/src/app/features/enrolment/README.md`: gate, token `DEVICE_AUTH`, configuration key, banner, how P07 and later lanes obtain headers
- [ ] 11.2 Put the identity usage notes in the feature README only (the `README.md` of `packages/pos-core` belongs to lane 0A, so this change does not edit it)
- [ ] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L1 --base <wave base>` exits 0; paste its output in the report
- [ ] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendments and still open", updated with what the build found)
