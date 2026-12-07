# Tasks: MFL central outbox and bridge client (M09)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset from the template, harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L12, wave 4 (first of M09, M10). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-central-outbox-bridge/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436, outbox 3403) on `127.0.0.1`; database `mfl_outbox`; Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane (new dependencies: `@aws-sdk/client-lambda` exact pin, `@apidevtools/swagger-parser` or `ajv` if not present; report them).
Serverless 3.40.0 lessons: per-stage params, `functionResponseType: ReportBatchItemFailures` on the queue event, `exposedResponseHeaders`, `package.patterns` `dist/src/**`, no `${ssm:}` in the main file.
Bridge rule: `../DTE-SII-BRIDGE` is read only; no file of it changes; the fake bridge is built from the contract schemas. No real SII or AWS call in any test. No key, certificate or CAF anywhere; the certificate directory holds names and ARNs only.
Frozen inputs read only: K8 contract, E7b, E7, M02, M03, M05, E6 by name. `services/outbox/openapi/**` is not edited.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L12`) or create `feature/pos-mfl-central-outbox-bridge` from the wave base
- [ ] 0.2 Verify `git branch --show-current`, a clean `git status`, and `git -C ../DTE-SII-BRIDGE status --porcelain` empty; record the bridge commit
- [ ] 0.3 Confirm waves 1 to 3 are merged (M02 submission subpath, M03 cloud-kit k1 and credentials, M05 audit helpers, M06 relay client rules, M07 cloud relay)
- [ ] 0.4 Check ports 3403 and 55436 are free; start the database through the slot script; record the baseline (databases, roles, 0 user tables in `mfl_outbox`)

## 1. Contract fixtures and the fake bridge

- [ ] 1.1 Write failing test: `tests/fixtures/bridge-contract.excerpt.json` (schemas of `SignEnvelopeRequest`, `SignEnvelopeResponse`, `DispatchEnvelopeRequest`, `DispatchEnvelopeResponse`, `GetEnvelopeStatusRequest`, `GetEnvelopeStatusResponse`, `DispatchResultNotification`, `ErrorEnvelope`, `ErrorCode` enum of 10) equals what is extracted from `../DTE-SII-BRIDGE/docs/api-spec.yml` when the sibling is present (warning when absent)
- [ ] 1.2 Write the extraction script as a test helper and the excerpt with the bridge commit id; make pass
- [ ] 1.3 Write `FakeBridge` (validates every request against the schemas, scripted answers per scenario, claim ledger by correlation id with `claimed` and `resumed`, counts per folio); failing self-tests first

## 2. Database and intake

- [ ] 2.1 Write failing schema tests for the tables of `design.md` D1 (columns, unique constraints, forced RLS, grants, the two raw-SQL 23505 cases); write changesets `core/0001` to `core/0008` (the first two are byte copies of the M03 changesets; `0008` is `ledger_event_queue`); register in the harness; run `db:migrate` twice
- [ ] 2.2 Write failing tests for `relayDocuments` (all scenarios of `outbox-relay-and-store`: store and repeat, number conflict with the queued `AlertRaised` event, `settings` in every 200 answer (A-19), `NumberAssigned` and `SubmissionChanged` events in the same transaction (A-17), item refusals, limits, maximum batch, credentials including the audience `mfl-fiscal-config` refusal (A-23), suspended tenant)
- [ ] 2.3 Implement intake, the hold computation, the `settings` member and the ledger event queue with the `LedgerFeed` and `AlertSink` ports and their fakes (testing seam); make pass
- [ ] 2.3a Write failing tests for the ledger sender (the four scenarios of "Ledger events and alerts reach fiscal-config through `applyLedgerEvents`", with a fake fiscal-config server that validates every request against the E7b `applyLedgerEvents` schema, and `LedgerCredentialProvider` fake); implement the real adapters (`FiscalConfigLedgerClient`, `AlertSink` writing `AlertRaised`) and the scheduled sender; make pass
- [ ] 2.4 Write failing tests for summary, oldest unsent, counts, `getSubmissionStatuses`; implement; make pass

## 3. Dispatcher and bridge client

- [ ] 3.1 Write failing tests for promotion and release guards (default window, zero window, added failing guard)
- [ ] 3.2 Write failing tests for the happy path, stable correlation id over 5 retries, no secrets out, missing reference
- [ ] 3.2a Write failing tests for the issuer data (S-1 amendment A-18, scenarios "Issuer data from the legal entity" and "Missing resolution"): `LegalEntityIssuerDirectory` fake and the `ConfiguredIssuerDirectory` fallback (`LEGAL_ENTITY_ISSUER_REFS`), the `signEnvelope` body fields, `VALIDATION_ERROR` with `details.field`
- [ ] 3.3 Implement `BridgeClient` port, `LambdaBridgeClient` (injected client; never constructed in tests), `BridgeCertificateDirectory`, `LegalEntityIssuerDirectory` with `ConfiguredIssuerDirectory`, the dispatcher tick and the lease marker; make pass
- [ ] 3.4 Write failing tests for crash after accept (`resumed`), two dispatchers over 100 documents, transport failure delays 60, 120 and 240 s with a fake clock; make pass
- [ ] 3.5 Write failing tests for each answer class (`SII_UNAVAILABLE`, `SII_REJECTED`, `SII_IN_DOUBT`, `DUPLICATE_FOLIO`, HTML body), no resend of `in_doubt` and `rejected` over 10 ticks, attempt limit 20; implement the interpretation through `createChileSubmissionProfile()`; make pass

## 4. Results and in-doubt queue

- [ ] 4.1 Write failing tests for the notification consumer (accepted twice, conflicting later outcome, failed outcome, queue batch with an unknown id and a poison body, DLQ after 5 receives with a fake queue)
- [ ] 4.2 Implement the consumer with batch item failures; make pass
- [ ] 4.3 Write failing tests for `checkInDoubtStatus` (one `getEnvelopeStatus`, no dispatch, `still_unknown`, no track id, rate limit 7th, bridge down) and `resolveInDoubt` (accepted with reference, second resolution); implement; make pass

## 5. Console and terminal-facing API

- [ ] 5.1 Write failing conformance test against `outbox.v1.yaml`: the 13 routes exist with the right method, path, permission and scheme; success examples validate; the 5 operations of M10 are listed as pending; no extra route
- [ ] 5.2 Write failing tests for the retry matrix (8 statuses, 2 accepted), settings (default, range errors, stale `If-Match`), fetch by key (found, three uniform 404 cases, no markers), documents carry no bytes; implement the handlers; make pass
- [ ] 5.3 Write failing test for the Serverless config: `serverless package --stage local` with no credentials, queue event with `functionResponseType`, `package.patterns` `dist/src/**`, no `${ssm:}` in the main file; write `serverless.yml`, `params/local.yml`, the dev server on 3403; make pass

## 6. Soak and refactor

- [ ] 6.1 Write the soak test: 5,000 documents relayed in batches of 100 by 5 concurrent relays, dispatched by 2 dispatchers against the fake bridge with 5 percent `SII_UNAVAILABLE` and 1 percent `SII_IN_DOUBT`; assert each folio claimed once, no `in_doubt` document called again, counts by status sum to 5,000, `oldestUnsentAgeSeconds` falls to null at the end; record runtime
- [ ] 6.2 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps` (the outbox imports no `signing-cl`), `check:openapi`, `scripts/check-lane-ownership.mjs L12`

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 7.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [ ] 7.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [ ] 8.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [ ] 8.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [ ] 8.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [ ] 8.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [ ] 8.6 Write the report `openspec/changes/pos-mfl-central-outbox-bridge/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the dev server of `services/outbox` on `127.0.0.1:3403` with the fake bridge started by `npm run dev:fake-bridge`. Tokens are generated at run time by the test issuer and never pasted into the report.

- [ ] 9.1 Start the database, the fake bridge and the dev server through the slot script; replay the golden `tenant-activated` event
- [ ] 9.2 `curl -i -X POST http://127.0.0.1:3403/v1/relay/documents` with a branch-server token and one generated document: 200 with `stored`; the same body again: `duplicate`; the same number with another hash: `rejected` `NUMBER_CONFLICT`
- [ ] 9.3 `curl http://127.0.0.1:3403/v1/outbox/documents` and `.../summary` (auditor token): the document is `held` with `holdUntil`; set the hold window to 0 with `PUT /v1/outbox/settings` (`If-Match: "0"`), relay another document, run `npm run dispatch:once`, and read it as `sent`
- [ ] 9.4 Script the fake bridge to answer `SII_IN_DOUBT` for a third document; read `/v1/outbox/in-doubt`; `POST .../status-checks`; `POST .../resolutions` with a note; confirm `retries` on the in-doubt document answers 409 `IN_DOUBT_NO_BLIND_RESEND` and the fake logged no second dispatch
- [ ] 9.5 `curl .../v1/documents/by-key/<key>` with a terminal token of the store: 200; with another store: 404 identical to an unknown key
- [ ] 9.6 Restore the database to the baseline, stop servers, `db:destroy`; record commands and statuses with no token or key text

## 10. E2E Testing with Playwright MCP

- [ ] 10.1 Record N/A: no user interface in this change; the console (M13) has its own specs, run in wave 6 (P23)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Update `services/outbox/README.md` (tables, dispatcher rules, bridge client, certificate directory, queue settings, in-doubt runbook, certificate directory and issuer directory configuration, the `getLegalEntity` gap) with commands copy-pasted from a green run
- [ ] 11.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 11.3 Run `openspec validate pos-mfl-central-outbox-bridge --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
