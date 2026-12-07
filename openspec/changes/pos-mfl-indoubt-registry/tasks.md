# Tasks: MFL in-doubt registry (M10)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset from the template, harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L12, wave 4 (second of M09, M10). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-indoubt-registry/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436, outbox 3403, local 3401, cloud 3402) on `127.0.0.1`; database `mfl_outbox` (the matrix uses in-memory stores for instances); Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane.
Legal caution: AN-1 and AN-2 are profile data and UNCONFIRMED (OQ-5, OQ-17); no text of the code, console or report may say they are legally valid.
Frozen inputs read only: E7, E7b, E6, M02, M05, M06, M07, M09 changes by name; `services/outbox/openapi/**` is not edited. The two edits to M09 files are listed in `design.md` D7 and reported.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L12`) shared with M09
- [ ] 0.2 Verify `git branch --show-current`, a clean `git status`, and that M09 is committed (`npm run test:unit -w @cc-suit/outbox` green)
- [ ] 0.3 Check ports are free; start the database through the slot script; record the baseline (databases, roles, tables of `mfl_outbox` after M09)

## 1. Registry tables and publish

- [ ] 1.1 Write failing schema tests for `registry_entry`, `sale_key_pair`, `sale_key_pair_document` (columns, unique constraints including the partial unique per key, forced RLS, grants); write changesets `registry/0100` to `0102`; register in the harness; run `db:migrate` twice
- [ ] 1.2 Write failing tests for `publishRegistryEntries` (record and repeat, second instance, same instance another number, 201 entries, store scope, user token refused, `instanceCredential` of audience `mfl-fiscal-config` refused with 401 (A-23), `settings` member in every 200 answer with the version rule of M09 (A-19))
- [ ] 1.3 Implement publish with one transaction per call and the pair creation; make pass
- [ ] 1.4 Write failing tests for `lookupRegistryKey` (active is first, after resolution, uniform 404 across three cases); implement; make pass

## 2. Pairs, hold and release guard

- [ ] 2.1 Write failing tests for detection at publish and at relay, hold of both documents, pulling back a `queued` document, submitted document not moved, registry-first with documents later (pair not listed until both documents exist, `pairOpen` true meanwhile)
- [ ] 2.2 Implement detection, the `awaiting_documents` to `open` transition and `pairOpenGuard`; append the guard to `release-guards.ts` (edit 1 of D7) and write the guard-order test; make pass
- [ ] 2.3 Write failing tests for options (both unsubmitted, one submitted, in doubt) with unknown delivery evaluated as both values; implement through `createChileSubmissionProfile()`; make pass
- [ ] 2.4 Write failing tests for `listSaleKeyPairs`, `getSaleKeyPair` (two `PairDocument`s, `options`, `proposedOptionId`, scope, 404 for another tenant)

## 3. Resolution

- [ ] 3.1 Write failing tests for AN-1 (withdraw, `NumberSkipped` event with `duplicate_sale_key` in the M09 event queue (A-17), bridge sees nothing for the annulled document, submitted extra refused, option not offered, idempotent repeat versus `PAIR_ALREADY_RESOLVED`)
- [ ] 3.2 Implement AN-1 in one transaction with the audit event naming both documents; make pass
- [ ] 3.3 Write failing tests for AN-2 and its closing (follow up, close, wrong close), permissions and harness; implement; make pass
- [ ] 3.4 Write failing test for the refined `fetchDocumentBySigningKey` (`pair_open`, active entry's document, after resolution the kept one) and make the second edit of D7; make pass

## 4. Instance side

- [ ] 4.1 Write failing tests for the cloud `registry-check` extension with a fake outbox (record, 404, 503 with `inDoubt` false, 503 with `inDoubt` true and fail-closed from the cached `settings`, 2,000 ms timeout bound, capability added); implement `HttpRegistryClient` and the extension; make pass
- [ ] 4.1a Write failing tests for the settings rules (S-1 amendment A-19, the five scenarios of "Fail-closed is a tenant option read from the answers"): `RegistryClient.settings()` and `Submitter.settings()` newest `version` wins, operator fallback, toggle without restart, older version and failure keep the cache, no call to `getOutboxSettings`; implement `effective()` and wire it to the M05 engine option `settings.failClosedOnInDoubt`; make pass
- [ ] 4.2 Add the registry cases to the `mfl-cloud` conformance target: 5 cases pass, 62 in all; make pass
- [ ] 4.3 Write failing tests for the local `registry-client` extension through `asLocalHost` (publisher for every kind, no capability for `local`, capability and client for `standby`, 10-minute outage and exactly-once eventual publish, never blocks signing, high-water of published ids); implement; make pass
- [ ] 4.4 Write failing test: `document.signed.unchecked` audit event on an unchecked signature (cloud and standby); confirm it passes with the M05 behaviour

## 5. Fault matrix

- [ ] 5.1 Write the matrix harness (engines with in-memory stores, scripted terminal, fault injectors, real outbox, fake bridge) and the README of terminal assumptions; failing test for S1 first
- [ ] 5.2 Write S2 to S8 one at a time, each failing first, then make it pass by fixing the product code if the invariant fails (never by loosening an invariant)
- [ ] 5.3 Write the timing variants for S3 and S5 with seeds 1 to 20 and the invariant checker for the 5 invariants; record the 46 runs
- [ ] 5.4 Write the three mutants and the test that S5, S2 and S3 fail for them
- [ ] 5.5 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `check:openapi`, `scripts/check-lane-ownership.mjs L12`

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 6.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 6.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [ ] 6.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 7. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [ ] 7.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [ ] 7.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [ ] 7.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [ ] 7.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [ ] 7.6 Write the report `openspec/changes/pos-mfl-indoubt-registry/reports/YYYY-MM-DD-step-7-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 7.7 Mark this step complete only after the tests pass and the report exists

## 8. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the dev servers of `services/outbox` (3403), with the fake bridge, and the cloud instance (3402) pointed at it. Tokens are generated at run time and never pasted.

- [ ] 8.1 Start the database, the fake bridge, the outbox and the cloud instance through the slot script; seed a tenant, a lease and key material as in M07 task 9.1
- [ ] 8.2 `curl -X POST .../v1/registry/entries` as instance A for key K (number 17), then as instance B (number 402): second answer `pair_detected`; `curl .../v1/registry/keys/K`: `pairOpen` true; `curl` an unknown key and a key of another store: identical 404
- [ ] 8.3 Relay both documents; `curl .../v1/registry/pairs`: one `open` pair with two documents and options; `curl .../v1/outbox/documents`: both `held`; run `npm run dispatch:once`: the fake bridge logs no call
- [ ] 8.4 `curl -X POST .../v1/registry/pairs/{id}/resolutions` with AN-1, a kept document and a note: the extra is `annulled`; repeat with the same `Idempotency-Key` (replay) and without (409 `PAIR_ALREADY_RESOLVED`); run `dispatch:once` and confirm one dispatch for the kept document
- [ ] 8.5 Cloud: sign with the same key through `http://127.0.0.1:3402/fiscal/v1/sign` while the registry knows it: 409 `KEY_SIGNED_ELSEWHERE`; `curl .../v1/documents/by-key/K` returns the kept document
- [ ] 8.6 Restore the database, stop servers, `db:destroy`; record commands and statuses with no token or key text

## 9. E2E Testing with Playwright MCP

- [ ] 9.1 Record N/A: no user interface in this change. The in-doubt and pair screens belong to M13; Playwright runs in wave 6 (P23)

## 10. Update Technical Documentation (MANDATORY)

- [ ] 10.1 Update `services/outbox/README.md` (registry, pairs, options, closing rule, fault-matrix guide), `services/local-instance/src/extensions/registry-client/README.md` and `services/cloud-instance/src/extensions/registry-check/README.md` (the extension folders are this lane's; the service READMEs belong to M06 and M07) with commands copy-pasted from a green run
- [ ] 10.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 10.3 Run `openspec validate pos-mfl-indoubt-registry --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
