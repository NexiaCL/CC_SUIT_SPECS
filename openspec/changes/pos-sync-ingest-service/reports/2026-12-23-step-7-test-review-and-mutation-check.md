# Step 7 Report - Review of existing tests, scenario map, mutation spot check

- Date: 2026-12-23
- Change: pos-sync-ingest-service
- Agent: cc-pos-agent (lane c12 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`)

## 7.1 Unit tests of the touched workspaces and of the skeleton

Node 22.22.3, `--maxWorkers=2`, run from each workspace folder (`npx jest --selectProjects unit --maxWorkers=2`):

| Workspace | Suites | Tests |
|---|---|---|
| `packages/cloud-kit` | 12 passed | 71 passed, 1 skipped, 72 total |
| `packages/sync-store-pg` | 7 passed | 57 passed |
| `services/sync` | 29 passed | 326 passed |
| root (`npx jest --selectProjects unit`; E3 skeleton `workspaces`, `scripts`, `stubs`, `paths`, `ownership` and the rest) | 53 passed, 2 failed, 55 total (194 s) | 638 passed, 2 failed, 3 skipped, 643 total |

- The 2 failures are the known red of the base, not of this change: `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` (drift of `eslint.config.mjs` and `scripts/check-secrets.sh` against the sibling repositories: a user decision). No stub test was edited and no frozen contract test was touched.
- The 1 skipped test of `cloud-kit` is the hash check of `test-support/provenance.test.ts` (it runs only with `VENDOR_SIBLINGS_DIR`). Run with the variable set, it failed because it read the sources from the working tree of `CC_SUIT_TENANT_ADMIN`, which has since moved them under `backend/` (difference B-8 of `design.md`). The test now reads the source with `git show <commit>:<path>` and the check was also done by hand: the 10 sources at commit `3f1c6d36e571b1fb83a187377825f18cde928574` hash to the values of `PROVENANCE.md`, and `src/db/tenant-id.ts` (not adapted) equals its source apart from the header line.
- Database projects (`npx jest --selectProjects db --runInBand`, from each workspace, database `pos_sync` of the Docker project `par-c12`): `cloud-kit` 2 passed; `services/sync` 6 suites, 42 passed; `sync-store-pg` first run 119 passed and 1 failed (see B-6 of `design.md`: the coverage audit of `tables.isolation.test.ts` listed the tables of P05 and P13, which share `pos_sync`); fixed in this session (commit `test(sync-store-pg): audit only its four tables ...`), then 9 of 9 in that file.

## 7.2 Scenario map

Test paths are relative to the repository (`CC_SUIT_POS`). "conformance" is `packages/sync-store-pg/src/receiver/pg-cloud.conformance.db.test.ts`, which runs the 89 tests of `runSyncConformance('pg-cloud', factory, {role: 'CLOUD'})`; its ids are written `block.id`. All 77 scenarios have at least one test. The mutation check (7.3) then found two rules that no test pinned, although a scenario names them: they now have a test (marked new).

### cloud-kit-tenancy-auth (23)

| Scenario | Test file | Test name |
|---|---|---|
| Tenant value is transaction local | `packages/cloud-kit/src/db/tenant-transaction.db.test.ts` | the tenant value is transaction local on one pooled connection |
| Invalid tenant id | `.../db/tenant-transaction.test.ts` | accepts a lower-case UUID and refuses anything else; rejects an invalid id before opening a connection |
| Rollback and release | `.../db/tenant-transaction.db.test.ts`, `tenant-transaction.test.ts` | rolls back an insert when the work throws and releases the connection; rolls back, rethrows the same error and releases once |
| Unknown route | `.../http/http.test.ts` | answers an unknown route 404 NOT_FOUND without a stack |
| Import boundary | `.../http/import-boundary.test.ts` | imports neither pg, aws-lambda nor a node module other than node:crypto |
| Memoised runtime | `.../lambda/api-handler.test.ts` | builds the runtime once for three invocations |
| Failed start is retried and hides the cause | `.../lambda/api-handler.test.ts` | answers 500 INTERNAL_ERROR without the cause and retries the start on the next call |
| Golden tokens as user tokens | `.../auth/verify.test.ts` | refuses all 12 in user mode |
| A valid user token | `.../auth/verify.test.ts` | accepts a valid user token |
| Algorithm confusion | `.../auth/verify.test.ts` | refuses alg none and HS256 signed with the public key text |
| Golden tokens as device tokens | `.../auth/verify.test.ts` | accepts entries 1 and 2 in device mode and refuses 3 to 12 with the reason of the fixture |
| Expiry grace is opt-in | `.../auth/verify.test.ts` | expiry grace is opt-in; refuses a grace outside 0 to 604,800 at construction |
| Not-before skew | `.../auth/verify.test.ts` | applies a 60 s not-before skew: 59 s accepted, 61 s refused |
| Role and node type disagree | `.../auth/verify.test.ts` | refuses a token that is validly signed but disagrees on role and node type |
| Store scope disagrees with `store_id` | `.../auth/verify.test.ts` | refuses a store scope that differs from store_id |
| Plain http refused outside the local stage | `.../auth/key-set.test.ts`, `services/sync/src/core/compose.test.ts` | refuses plain http outside the local stage, naming only K2_JWKS_URL; refuses a non-https JWKS URL and names K2_JWKS_URL, never the URL |
| Loopback allowed locally | `.../auth/key-set.test.ts` | accepts loopback http with ADAPTERS=local only for loopback hosts |
| Oversized and slow responses | `.../auth/key-set.test.ts` | refuses a body of 65,537 bytes and keeps the previous good set; times out after 3,000 ms (manual timer) ... |
| Unknown key id refetch limit | `.../auth/key-set.test.ts` | refetches an unknown kid at most once per 30 s (5 tokens in 10 s fetch once) |
| Persistent last good set | `.../auth/key-set.test.ts` | loads the stored set when the network is down after a restart; keeps the last good set when a refetch returns an invalid set ... |
| Short modulus | `.../auth/key-set.test.ts`, `verify.test.ts` | ignores a key of 2,016 bits; refuses a token signed by a key of 2,016 bits as unknown |
| Error names the variable only | `.../config/config.test.ts`, `services/sync/src/config/config.test.ts` | names the variable and never prints a value |
| Provenance check | `packages/cloud-kit/test-support/provenance.test.ts` | has one entry with a 64-character hash and a commit for every copied file; records the adapted flag the file header states; (with `VENDOR_SIBLINGS_DIR`) an unadapted file hashes like its source at the recorded commit |

### sync-ingest-http-api (17)

| Scenario | Test file | Test name |
|---|---|---|
| Unauthenticated request is not parsed | `packages/sync-store-pg/src/http/sync-handlers.test.ts` | does not read the body of an unauthenticated request |
| Oversize body | `.../sync-handlers.test.ts` | answers 413 BATCH_TOO_LARGE for a body of 1,048,577 bytes and never calls the receiver (no receiver, no connection) |
| Version header missing or 2 | `.../sync-handlers.test.ts` | answers 426 with supportedMajorVersions [1] when the version header is %s |
| Unknown member | `.../sync-handlers.test.ts` | answers 400 INVALID_REQUEST for an unknown member without echoing it |
| Header and body versions differ | `.../sync-handlers.test.ts` | answers 400 when the body is not JSON and when the body apiVersion differs from the header |
| Another store | `.../sync-handlers.test.ts` | answers 403 STORE_MISMATCH when the batch store is not the store of the caller; answers the store mismatch before the receiver is called (new) |
| Event list | `services/sync/src/serverless-config.test.ts` | has one api function with exactly the six sync-v1 events |
| Headers on success and on error | `.../sync-handlers.test.ts` | carries the two base headers always and the batch headers only on a successful upload |
| Recall route at the cloud | `.../sync-handlers.test.ts` | answers 404 NOT_SUPPORTED for the recall routes at the cloud, with a valid token |
| Import boundary | `packages/sync-store-pg/src/http/import-boundary.test.ts` | imports neither aws-lambda, express nor pg |
| Handlers run against the in-memory server | `.../sync-handlers.test.ts` | serves the recall routes through the same status and header rules (every test of the file builds the handlers over `createInMemorySyncServer`) |
| Wildcard refused | `services/sync/src/config/config.test.ts`, `serverless-config.test.ts` | refuses a wildcard origin outside the local stage only; has no SSM lookup ... and no wildcard origin in any params file |
| Package content | `tests/services/serverless-package.test.ts` | exits 0 with no AWS variables and packages dist/src/** and package.json only |
| Log scan | `.../sync-handlers.test.ts` | logs counts and never the body text, the hash or the token |
| Port conflict | `services/sync/src/local/server.test.ts` | exits with a message naming POS_SYNC_PORT when the port is taken, without a stack trace |
| Bound to loopback | `.../local/server.test.ts` | binds to the loopback address only and answers 401 without a token |
| Timing | `packages/sync-store-pg/src/receiver/timing.db.test.ts` | processes 100 new items of about 4 KiB in under the placeholder |

### sync-store-pg (37)

| Scenario | Test file | Test name |
|---|---|---|
| Full run in role CLOUD | conformance | the 89 tests (wire 20, matrix 23, ack 7, hwm 8, gaps 12, isolation 4, alert 4, durability 2, skew 4, chaos 5) |
| Chaos over 200 sales ends with exactly 200 rows | conformance; `.../receiver/extensions.db.test.ts` | chaos.two-hundred-sales-over-a-chaotic-link; 100 parallel batches ... all answer 200 with no deadlock (200 sales stored) |
| Layer L5 proof | `.../receiver/layer-proof.db.test.ts` | passes every scenario named by duplicate-layers.json for L5 in role CLOUD |
| Cross-tenant read returns nothing | `packages/sync-store-pg/src/tables.isolation.test.ts` | a transaction of tenant B selects 0 rows of tenant A from each of the 4 tables |
| Insert with another tenant's id | `.../tables.isolation.test.ts` | an insert with another tenant id fails with a row-level security violation |
| Items are immutable | `.../tables.isolation.test.ts` | refuses UPDATE and DELETE of an item and leaves the row unchanged; the trigger also refuses the migrator |
| Changelog hygiene | `.../changelog-shared.test.ts`, `tests/services/check-service-changelogs.test.ts` | has a rollback and a changeset id equal to the file name in each file; grants only SELECT and INSERT on sync_item; `npm run check:service-changelogs` |
| Shared header | `.../changelog-shared.test.ts` | holds exactly the four files in the core range; carries the shared header and no object beyond its own |
| Parallel uploads of the same keys | `.../receiver/extensions.db.test.ts`; conformance | two parallel uploads of the same 50 keys give 50 ACCEPTED and 50 ALREADY_KNOWN in total; matrix.concurrent-uploads-of-the-same-keys |
| No deadlock between batches | `.../extensions.db.test.ts` | 100 parallel batches that hold terminals T1 then T2 and T2 then T1 all answer 200 with no deadlock |
| Commit failure leaves nothing | conformance | durability.a-failed-commit-stores-no-part-of-the-batch; wire.unavailable-leaves-nothing-behind |
| Restart keeps keys, mark and gaps | conformance | durability.restart-keeps-keys-marks-and-gaps; ack.acknowledged-data-survives-a-restart |
| Row 4 across kinds | conformance | matrix.uuid-reused-across-kinds; matrix.every-kind-has-the-same-rows |
| Row 3 wins over row 4 | conformance | matrix.both-rows-apply-row-3-wins |
| One row for a large jump | `.../ranges.test.ts`; conformance | a jump stores one OPEN range for any size; gaps.large-jump-stays-small |
| Property test against a per-number model | `.../ranges.test.ts` | keeps 1,000 seeded operations equal to the model with the invariants intact; catches a deliberately overlapping and an unmerged list |
| Answer lists at most 20 ranges | `.../ranges.test.ts`; conformance | lists at most the maximum, ascending, and counts every open number; gaps.twenty-ranges-at-most |
| Deduplication | `.../alerts.test.ts`; conformance; `.../tables.isolation.test.ts` | derives the dedup key per code; alert.same-condition-replayed-raises-one-alert; keeps the alert key unique per tenant, code and dedup key |
| Notifier failure | conformance | alert.sink-failure-does-not-lose-the-rejection |
| Severity and content | `.../alerts.test.ts`; conformance | takes the severity of the E5 table for each of the 7 codes; alert.severity-table; alert.alert-has-no-secrets |
| Store mismatch | conformance | matrix.terminal-moved-to-another-store; wire.wrong-store-in-the-request |
| Terminal reads another terminal | conformance | hwm.scope-of-the-query; wire.a-terminal-uploads-for-another-terminal |
| Hook sees only new items | `.../extensions.db.test.ts` | receives only the new items and sees them in the same transaction |
| Hook failure rolls back | `.../extensions.db.test.ts` | a throwing hook rolls the request back (503) and a retry with a working hook accepts all |
| Sale and return accepted | `.../body-validator.test.ts`, `.../receiver/body-validator.db.test.ts`; conformance | accepts a sale and a return; accepts a sale and a return, mark 2, no gap; wire.sale-and-return-kinds-accepted |
| Other kind value rejected | the same two files; conformance | rejects another kind value with BODY_KIND_INVALID; rejects REFUND ... storing nothing and raising no alert; wire.other-kind-value-rejected |
| Missing, lower-case or non-string kind | the same two files; conformance | rejects the missing, lower-case or non-string kind %j; wire.missing-lower-case-or-non-string-kind-rejected |
| Kind not read for other kinds | the same two files; conformance | does not read kind for the other kinds; does not read kind for a TILL_EVENT; wire.the-kind-rule-applies-to-sale-items-only |
| Rejected kind leaves no hole ... corrected resend | `.../body-validator.db.test.ts`; conformance | answers a corrected resend of a rejected key with ACCEPTED; matrix.a-rejected-key-leaves-no-trace-in-the-uuid-index |
| Replay is answered before the validator | `.../body-validator.db.test.ts`; conformance | answers a replay of a stored sale ALREADY_KNOWN even when the validator now refuses every body; matrix.row-2-before-the-validator |
| Identity members disagree | `.../body-validator.test.ts`, `.../body-validator.db.test.ts` | rejects an identity member that differs from the key part with VALIDATION_FAILED (and stores nothing) |
| Members absent | `.../body-validator.test.ts`, `.../body-validator.db.test.ts` | accepts equal and absent identity members; accepts a body whose identity members are absent |
| Same rules as the conformance fixture | `.../body-validator.test.ts`, `.../body-validator.db.test.ts` | answers like saleKindValidator of the E5 fixtures for the kind rule over the same bodies; the A-12 scenarios run through both validators |
| Default cloud behaviour unchanged | `.../extensions.db.test.ts` | default cloud behaviour: CLOUD_ACKNOWLEDGED and the recall operations answer 404 NOT_SUPPORTED |
| Branch role answers level 1 | `.../extensions.db.test.ts` | role BRANCH answers level 1 for a new item and the reader level for a replay |
| Reader reports a downstream rejection | `.../extensions.db.test.ts` | a reader that reports a downstream rejection makes the status query answer REJECTED by CLOUD |
| Recall port is used | `.../extensions.db.test.ts` | the recall port is called once with the caller context and its answer is returned |

## 7.3 Mutation spot check by hand

Each mutation was applied with `sed` to the committed file, the named test run, then the file restored from its backup (`git diff` empty after each).

| # | Rule (risk of `design.md`) | Mutation | Test that failed | Result |
|---|---|---|---|---|
| M1 | Concurrency: advisory lock per terminal in ascending order (D5, risk 1) | `receiver.ts` line 183: the loop taking `LOCK_TERMINAL` commented out | `extensions.db.test.ts` "100 parallel batches that hold terminals T1 then T2 and T2 then T1 all answer 200 with no deadlock" (1 failed, 7 passed) | caught |
| M2 | Gap range code (D5, risk 3) | `ranges.ts` line 78: `sequence === mark + 1` changed to `mark + 2` | `ranges.test.ts` "accepts m+1 in order and moves the mark" and the 1,000-operation property test (2 failed, 15 passed) | caught |
| M3 | Order of checks, store scope before the receiver (D7, security) | `sync-handlers.ts` line 95: `parsed.storeId !== caller.storeId` replaced by `false` | none of the 14 existing tests (the receiver repeats the check at its line 176, so the answer was the same) | survived; test added: "answers the store mismatch before the receiver is called" (receiver double never called); with the mutation 1 failed and 14 passed, restored 15 passed |
| M4 | Exactly once: `ON CONFLICT DO NOTHING` of the item insert (D5, risk 1) | `statements.ts` line 20: the clause removed | none of the 97 tests of `extensions.db` and the conformance (the advisory lock serialises a terminal, so the clause is never exercised) | survived; test added: `statements.db.test.ts` (inserts the same key twice, expects 1 then 0 rows and no error); with the mutation it failed, restored it passed |

Not mutated: the tenant rule (taken only from the token) is pinned by `guards.test.ts` and by the curl run of step 9 (a token of tenant B sees only its own space).

## Outcome

- Step 7 status: PASS (the 2 red tests of the unit run are the known red of the base).
- Code and test changes of this step: `packages/sync-store-pg/src/tables.isolation.test.ts` (B-6), `src/http/sync-handlers.test.ts` and `src/receiver/statements.db.test.ts` (B-7), `packages/cloud-kit/test-support/provenance.test.ts` (B-8).
- Blocking issues: none.
