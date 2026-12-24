# Steps 10 and 11 Report - E2E (N/A) and Technical Documentation

- Date: 2026-12-23
- Change: pos-sync-ingest-service
- Agent: cc-pos-agent (lane c12 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`)

## Step 10: E2E with Playwright (task 10.1)

Not applicable. This change has no UI and no screen: it builds a library of helpers (`cloud-kit`), a PostgreSQL receiver with its HTTP handlers (`sync-store-pg`) and a Lambda service (`services/sync`). Its routes are exercised by the curl run of step 9 and by the database conformance suite. Playwright runs in wave 6 only, on the terminal and the console screens.

## Step 11: documentation (tasks 11.1, 11.2)

| Task | File | Commit |
|---|---|---|
| 11.1 | `packages/cloud-kit/README.md` (entries, verifier modes, the copy rule and provenance, test support) | `docs(sync): document cloud-kit, sync-store-pg and the sync ingest routes` and the reword `docs(cloud-kit): keep the README free of the private-key strings ...` |
| 11.1 | `packages/sync-store-pg/README.md` (tables, the acceptance matrix in SQL terms, hooks and extension points, the HTTP handlers, how the branch server reuses them and the DDL, conformance) | same commit |
| 11.1 | `services/sync/README.md`, new section "Sync ingest (P12)" (six routes, answers, headers, logs, local run, params) | same commit |
| 11.2 | `services/sync/CLAUDE.md` (new): tenant only from the token, no body in logs, receivers must pass `runSyncConformance`, exactly-once pair (lock plus `ON CONFLICT`), SQL only in `statements.ts`, shared changelog files, frozen inputs, minimal changes (the service is deployed) | same commit |

`tests/docs/readmes.test.ts` (each README names its boundary and its commands) passes with the new files.

## Task 11.3: numbers of the build

- **Suite counts per block** (`runSyncConformance('pg-cloud', ..., {role: 'CLOUD'})`, 89 of 89 passed, 0 skipped): wire 20, matrix 23, ack 7, hwm 8, gaps 12, isolation 4, alert 4, durability 2, skew 4, chaos 5. Other blocks of the package: unit 58 tests in 7 suites; the receiver, validator, extension, layer-proof, timing and statement database tests make the 121 of the database project.
- **Chaos**: the 20 seeds `1..20` (`CHAOS_SEEDS` of `packages/sync-core/conformance/blocks/chaos.ts`) run inside `chaos.two-hundred-sales-over-a-chaotic-link` (17.0 s in the verbose run of this session, under a 60 s limit; 56.3 s was seen at load average 20 to 30 during the build) and the kill sweep `chaos.kill-at-every-await` (5.8 s); both passed. Also: `100 parallel batches ... no deadlock` (200 sales stored) and the parallel upload of the same 50 keys (50 `ACCEPTED`, 50 `ALREADY_KNOWN`).
- **Timing of the 100-item batch** (about 4 KiB each, placeholder 1,500 ms): 410 ms at build time; 819 ms in the first database run of this session and 313 ms in the last (the first under more load).
- **Dependencies** (declared in the workspaces' own `package.json`, no root change, no lockfile change in this session): `cloud-kit` `pg`, dev `@types/aws-lambda`, `@types/pg`; `sync-store-pg` `ajv`, `ajv-formats`, `pg`, dev `@types/pg`; `services/sync` `ajv`, `ajv-formats`, `jose` (listed by E3; no source file of the three workspaces imports it, the verifier uses `node:crypto`), `pg`, `zod`, `@aws-sdk/client-ssm` (added by the deploy change), dev `@types/aws-lambda`, `@types/pg`, `serverless` `^3.40.0`. `esbuild` for the bundle is the root one.
- **`vendor/k2/` at build time (A-20)**: populated (`VENDOR_SOURCE.json`: source `CC_SUIT_ADMIN` `contracts/k2/**`, commit `5031b79c7f50feaafe17aaa7fa5635ed925d0ce7`, 25 files, copied 2026-12-09, plus the manifest), no `PENDING` file. Checked again in this session (`check:vendor` exit 0). No golden test is `todo`.

## Task 11.4: differences with `design.md`

The build and this closing session found ten differences (B-1 to B-10). They are written in `design.md` (new section "Differences found by the build") and the texts they change were edited first: design D7 and D8, and the requirements "Same handlers for the cloud and the branch server" and "CORS and packaging" of `specs/sync-ingest-http-api/spec.md`. None touches a frozen contract (`contracts/sync-v1`, `vendor/k2`): the six routes, the headers and the schemas are as frozen. The confirmation of the orchestrator named by the task is not given by this lane, so task 11.4 stays unticked in `tasks.md` with that reason.

| # | Difference | Code or test change |
|---|---|---|
| B-1 | params files are `services/sync/params/<stage>.yml` (plus `release`) | none |
| B-2 | CORS allows and exposes six headers each | none |
| B-3 | handlers exported from the package root | none |
| B-4 | no `Retry-After` from the service (API Gateway answers 429) | none |
| B-5 | `serverless.yml` holds more than six events and a second function | none |
| B-6 | the table isolation test audits only its four tables | `tables.isolation.test.ts` |
| B-7 | two rules no test pinned (found by the mutation check) | `sync-handlers.test.ts`, `statements.db.test.ts` |
| B-8 | the provenance test reads the source at the recorded commit | `provenance.test.ts` |
| B-9 | `runLayerProof` argument order in the task text | none |
| B-10 | the sentence "every response carries the two headers" is too wide: a method or path under the `ANY` suspended-sales events that the contract does not define gets the router's generic 404 | none (spec text and D8 scoped to the nine contract operations) |

## Task 11.5: inputs the change needed that no frozen contract provides (`design.md` D9)

| # | Finding | What was done | State found now |
|---|---|---|---|
| F-1 | no shared place for the HTTP adapter | the neutral handlers live in `packages/sync-store-pg/src/http` | `services/branch-server/src/compose.ts` imports `createSyncHandlers` from `@cc-suit/sync-store-pg` |
| F-2 | the shape of the sale body is P01's | validator `createBodyValidator()` (`kind` `SALE` or `RETURN`, identity members equal to the key when present); `contracts/k5/sale-body-expectation.json` states the paths P13 reads | file present and copied into the bundle; the validator and its tests pass |
| F-3 | P20 needs a read-only role on `pos_sync` | no change here; P20 uses `pos_sync_app` with a read-only session | `services/reporting/src/db/readonly-pool.ts` and its isolation tests exist (not re-run here) |
| F-4 | the branch server needs the same DDL | the four files carry `-- shared: sync-store-pg`, no cloud-only object | `services/branch-server/db/changelog/core/0001` to `0004` and `tests/db/shared-ddl-parity.test.ts` exist |
| F-5 | JWKS must be https, but local and e2e runs are on loopback | loopback `http` accepted only with `ADAPTERS=local` (a test refuses it with `dev`) | used by the curl run of step 9 (JWKS on `127.0.0.1:3190`) |
| F-7 | P15 needs `role`, `ackLevelReader`, `recall`, `expGraceSeconds` and the key set store | extension points built in this change (task 5.8) | used by the branch server composition |
| F-6 (A-20) | K2 fixtures | read from `vendor/k2/` | see 11.3 |

## Check of the edited artifacts (CLAUDE.md section 7)

- `openspec status --change pos-sync-ingest-service`: `Progress: 4/4 artifacts complete` (proposal, design, specs, tasks, all `[x]`), "All artifacts complete!".
- `openspec validate pos-sync-ingest-service`: "Change 'pos-sync-ingest-service' is valid".

## Outcome

- Steps 10 and 11 status: PASS for 10.1, 11.1, 11.2, 11.3 and 11.5 (10.1 N/A with its reason). Task 11.4 stays open until the orchestrator confirms that the artifact edits touch no frozen contract.
- Blocking issues: none.
