# Lane 0B gate report (job 027b-wave0-mfl-contracts), 2026-12-09

Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027b-wave0-mfl-contracts/CC_SUIT_MFL`, branch `factory/027b-wave0-mfl-contracts`, `COMPOSE_PROJECT_NAME=027b-mfl`, Node 22.22.3. Logs: `.factory-worktrees/027b-wave0-mfl-contracts/logs/`. No tag cut; E6 s18, E7 s18, E7b s13 left to the orchestrator.

## 1. Full verify and database state
- Baseline (`db:up` + `db:migrate` through the slot script): databases `mfl_cloud,mfl_fiscal,mfl_local,mfl_outbox,postgres`; 5 application roles (`mfl_cloud_app, mfl_fiscal_app, mfl_local_app, mfl_migrator, mfl_outbox_app`) plus `postgres`; user tables in the four databases: only `databasechangelog` and `databasechangeloglock`.
- `npm run verify` (19 steps, not fast): `verify: 19 steps passed`, rc=0, 364 s. Root unit 73 suites, 1107 passed, 2 skipped (1109); workspaces: fiscal-port 25 suites 476 passed 1 skipped; test-signer 14 suites 287 passed; mfl-core 11 of 12 suites (1 skipped suite) 89 passed 1 skipped; other workspaces 13, 8, 22, 8 and 1-test stubs; db tests 7 suites 53 passed. web-build, web-build-check, image-check green.
- After the DB tests: `diff` of the snapshots is empty (DB_UNCHANGED); `git status` clean.
- SigningStore conformance on the fake: 16 cases SS-1 to SS-16 green; E7 conformance on the test signer green (in-process: 60 runnable, 3 http-binding cases skipped; the http target runs all 63).
- Later: `npm run verify:fast` rerun after the gate edits: 15 steps passed.

## 2. Placeholders
`rg -n 'pending-step' package.json` prints nothing (rc=1). `rg 'pending-step|implemented in E' package.json scripts/verify.mjs` prints nothing. (`scripts/pending-step.mjs` still exists as a file; no script refers to it.)

## 3. Shared drift (absolute paths)
`check-shared-drift: identical to .../CC_SUIT_MAESTRA`, `.../CC_SUIT_ADMIN`, `.../CC_SUIT_TENANT_ADMIN`; exit 0; no "skipped".

## 4. curl
- Local instance (compose profile local, `127.0.0.1:3401`): `GET /healthz` 200 `{"status":"ok"}`; `GET /nope` 404 `{"error":"NOT_FOUND"}`; `POST /healthz` 404 `{"error":"NOT_FOUND"}` (no stack). `curl --max-time 3 http://172.16.1.29:3401/healthz` (en0): `Failed to connect ... Couldn't connect to server` (rc 7), so the bind is loopback only. Container stopped, `db:destroy` run.
- Test-signer handler (throw-away esbuild bundle of `createTestSigner().handler` served on `127.0.0.1:3405`, files in the scratchpad, not committed): `POST /fiscal/v1/sign` golden receipt 200 `signed`; same body 200 `replayed`; quantity "2" 409 `KEY_REUSED_DIFFERENT_PAYLOAD`; `apiVersion "2"` 426 `UNSUPPORTED_API_VERSION`; 262,200-byte body 413 `PAYLOAD_TOO_LARGE`; `GET /sign` 405 with `allow: POST`; `/export-certificate` 404 `UNKNOWN_OPERATION`; `consult`, `folio-status`, `reconcile`, `submission-status` golden requests all 200. Not done: comparing each curl answer with its schema through the package validator (the conformance suite over `test-signer-http` does that in verify; I did not repeat it by curl). `/fiscal/v1/control` curled later: 404 UNKNOWN_OPERATION. Port 3405 free afterwards. (First attempt of the quantity case replayed because BSD `sed` did not change the file; redone with Node.)
- E7b fake (`tests/openapi/helpers/fake-server.ts` bundled temporarily as `tests/openapi/helpers/_gate-fake.cjs`, deleted, `127.0.0.1:3400`, `check-ports-free` first): `GET /v1/legal-entities` 200 `items`; `POST /v1/legal-entities {"unknown":1}` 422 `VALIDATION_FAILED`; `GET /v1/nope` 404 envelope, no stack; `POST /v1/stores/<uuid>/provisioning-codes` with the request example 201, `Cache-Control: no-store`. Port 3400 free afterwards. Real services: N/A, no service code in E7b.
- E6 16.2 smoke: `web/dist/web/browser` served on 4204, `curl -s http://127.0.0.1:4204/ | grep -c 'Content-Security-Policy'` prints `1`. Stopped.
- Three Serverless stubs `health`: N/A, no local server until M04, M07, M09 (unit tests only).

## 5. Mutation spot checks (E6 13.3), each restored from a copy; tree clean after
| Mutation | Detected by | Result |
|---|---|---|
| one leading space in `tsconfig.base.json` (shared file) | `check-shared-drift.sh`: "SHARED_MANIFEST.sha256 is stale for these files: tsconfig.base.json" | rc=1, detected |
| `ownership.json` lane `"0B"` to `"0Z"` | `tests/ownership` | rc=1, detected |
| `scripts/ports.json` 55436 to 55437 | `tests/docker` ports, compose-config, check-ports-free | rc=1, detected |
| `overrun` semantics: default `enforceLeaseEnd` true to false in `in-memory-signing-store.ts` | conformance in `packages/mfl-core` | 2 failed, detected |
| `shippable-allowlist.json` `test-signer` to `test-signe` | `assert-shippable`, `check-no-key-deps` tests | 6 failed, detected |
Notes: the first two attempts were wrong, not undetected: `test-support/local-database.ts` is not in the shared set, and a root `jest --testPathPattern` run does not reach the workspace tests (run them from `packages/mfl-core`). The Jest test `check-shared-drift` uses temporary copies, so the real-file mutation is caught by the script (the gate step), not by that test.

## 6. Cross-lane copies against POS (027a worktree, read only)
`with-docker-slot.sh` SAME (908d6d8d2d39...); `check-ports-free.mjs` SAME (dbcd66880a35...); `compose-project-name.mjs` DIFFERENT: diff is the prefix `pos-` vs `mfl-` in the comment and in the returned name (per-repo configuration, not drift); `compose.sh` DIFFERENT: one comment line says design `D6` in POS and `D8` in MFL (design-number reference, per-repo, not drift). No `check-ports-free*` or `compose-project-name*` variants beyond those files.

## 7. Documentation (once for E6, E7, E7b)
- Written: `packages/fiscal-port/README.md` (purpose, five operations, 20-line target example, capability table, version rules, export and verify), `packages/test-signer/README.md` (what it is, five non-fiscal markers, fault script, not-a-signer warning), `docs/onboarding-lanes.md` section "API contracts: where they are and how a lane changes them" (also carries the `pos-fiscal-port` contract note, owner `cc-suit-mfl`, consumer `cc-suit-pos`). `CONTRACT_MANIFEST.sha256` regenerated (READMEs are in the vendor set); `check:frozen` passes.
- Confirmed: `docs/dev-environment.md`, `docs/docker-slots.md`, `CLAUDE.md` (command table matches the 19-step verify), `services/fiscal-config/openapi/README.md` (exists, 178 lines).
- `design.md` of the three changes got a gate section (versions, memory, sizes, findings).
- For the orchestrator, E6 17.3 (no S-1 contract provides): `KeyHandle`/`Signer` shape (OQ-E6-4), extension host (OQ-E6-5), three ownership amendments (OQ-E6-3), ninth console area (OQ-E6-10), registry `settings()` accessor (A-19), K1/K2 vendor mechanism and `vendor/**` ownership remark (A-20), findings F-1 to F-7 of E6 `design.md`.
- E7 17.4: `docs/pos-platform/04-roadmap.md` row 2.9 wording (port plus plug-in interfaces and conformance suite) and the `factory/config.yaml` `sharedContracts` entry `pos-fiscal-port` are the orchestrator's; not edited.
- E7b 12.3: credential of the cloud instance (OQ-AP-5, audiences decided by A-23 and A-16), role names (OQ-AP-1, 13 permissions and 3 roles are working names), the way the 7 terminal-facing operations reach POS (finding F-A), the E6 type changes, and the E7 route-rule wording (E6 F-5, resolved in S-1 review).

## 8. Per-change ceremony items
- Test review (E6 13.1, E7 13.1/13.2, E7b 8.1): spec scenarios per capability (E6 183, E7 130, E7b 232) are covered by the suites listed in verify; I did NOT build a per-scenario table (scenario to test file) at the gate, the build sections wrote tests from the scenarios. Existing tests of other packages did not change (git diff of this gate touches only docs, READMEs, the manifest and one openapi test).
- Order independence (E6 13.2, E7b 8.2): a randomised run (`jest --randomize`, the unit project, 73 suites) found one real defect: `tests/openapi/no-export.test.ts` asserted a message set in its last `it`. Fixed (assertion in `afterAll`), passes twice under `--randomize`. No test reads the branch name; `GIT_*` appears only in tests that remove or ignore those variables (compose-project-name, hooks, isolated-env).
- E7 14.4 seed stability: the conformance runs inside verify and the two package runs are green; I did not run the plug-in conformance twice and diff the lease sets (not done, left unticked).
- E7 14.5: `check-lane-ownership.mjs 0B`: 788 paths, 4 outside = `vendor/k1/PENDING`, `vendor/k2/PENDING` and two `VENDOR_MANIFEST.sha256`, committed by the orchestrator identity (A-20); exit 1 is expected for those. No `/tmp` leftovers matching mfl, test-signer or fiscal; `/tmp/cc-docker-slots` empty.
- E7b 9.1/9.4: SHA-256 of every file under `services/*/openapi/` equal before and after (`OPENAPI_HASHES_EQUAL`); `check:openapi` 6 files 0 findings; `check:secrets` ok; `docker ps` showed no container of this change at the start.
- E6 14.5 teardown: `db:destroy` removed network and volume; `docker ps -a`, `docker volume ls` list nothing of `027b`; image `cc-suit-mfl-local-instance:local` (165 MB) removed with `docker rmi`.
- E6 14.6 numbers: slot script SHA-256 `908d6d8d...` equal to the POS copy; Liquibase peak 90 MiB of 512 MiB; 11 workspaces plus `web/`; key-guard closure 2 packages, 0 markers; 16 SigningStore cases; Node image `node:22.22-alpine`.
- Playwright: N/A (E6 16.1: shell has no user workflow, E7 16.1: no UI, E7b 11.1: no UI).

## Commits
Worktree `3e1c449` (docs, READMEs, manifest, no-export test). CC_SUIT_SPECS: this report, design notes and ticks (see commit in that repo).

## Addendum (coordinator follow-up, same day)
- **E7 14.4 seed stability:** `createZzPlugin` with `checkLeaseSet` wrapped to record its input; `runPluginConformance` run twice in one process (fixed seed 20261208, FP-P05). Each run: 13/13 cases passed, 1100 `checkLeaseSet` calls (the 1000 seeded sets plus the other cases), SHA-256 of the recorded sets `5658f9b6925ba6b61bd7a9e36114735cd89795e8964fe1ab9234e87a3a6e79dc` both times, equal. Log `logs/seed-stability.log`. Throw-away script outside the repo.
- **E7 15.3 schema check:** the answers curled from the test-signer (sign, consult, folio-status, reconcile, submission-status) validated with `createSchemaValidators` against their `*.response.schema.json`: all VALID; the error answers 409, 426, 413, 405, 404 against `error.schema.json`: all VALID. Log `logs/schema-validate.log`. Port 3405 free afterwards.
- **Scenario maps (E6 13.1, E7 13.1, E7b 8.1):** generated by a script outside the repo (scenario title words against test titles and file names; fallback on body words), written to `openspec/changes/<change>/reports/2026-12-09-lane-0B-scenario-map.md`. E6 183/183 and E7b 232/232 scenarios have a candidate file (8 and 5 weak); E7 125/130 plus five found by hand. Limit: a candidate file is evidence of coverage, not proof that each THEN is asserted. The E7 map also lists the existing tests changed since the stubs (fiscal-port-parity, boundaries, lint-openapi). I did not add tests; none were found missing.
- No `packages/` file edited, so no manifest regeneration was needed. All 4 previously open tasks are ticked.

## Release prep (2026-12-09, lane 0B, release-prep session)

Worktree `.factory-worktrees/027b-wave0-mfl-contracts/CC_SUIT_MFL`. The tag, the merge and the copy into POS are the orchestrator's (E7 18.5, E7b 13.4, E6 18.2 to 18.5).

- E6 18.1: `fiscal-port-parity.test.ts` un-skipped (the `describe.skip`, the UNSKIP-IN markers and the stale comment about the Lease directives removed; there was no `@ts-expect-error` left). `cd packages/mfl-core && npx jest src/ports/conformance/fiscal-port-parity`: 1 suite, 1 test passed. `tests/scaffold/skipped-tests.test.ts` now asserts the test is un-skipped with no marker (3 passed). Commit `e370341`.
- E7b 13.1: the fiscal-port parity tests of 7.5 (`tests/openapi/port-parity.test.ts`) were already live since the E7b build (no skip, no marker); they run inside `verify:fast`. Test 7.6 stays skipped (`tests/openapi/e1-parity.test.ts`, `UNSKIP-IN: pos-mfl-tenancy-and-auth`, `vendor/k2` PENDING, not this lane's).
- E7b 13.2: `npm run check:openapi` -> `lint-openapi: 6 files checked, 0 findings`, exit 0. `npm run verify:fast` -> `verify: 15 steps passed` (run twice, before and after the release commit).
- E7 18.1: `npm run contract:manifest -w @cc-suit/fiscal-port` -> `wrote vendor-files.json and CONTRACT_MANIFEST.sha256` (no file changed); `npm run check:frozen -w @cc-suit/fiscal-port` -> `the contract record is current and no released file changed`.
- E7 18.2: new `tests/scripts/fiscal-port-release-gate.test.ts` written first; it failed for the right reason (`RELEASES.json['1.0.0']` undefined, expected `15ac31cf...`; the 7-operations test passed). Then `RELEASES.json` got `"1.0.0": "15ac31cf33932206e0848aaf17ca32e0932f87a81c60b1476bee12919a3e5d6b"` (SHA-256 of `CONTRACT_MANIFEST.sha256`; `RELEASES.json` is in `vendor-files.json` but not in the manifest, so the digest does not change). Two existing tests assumed an empty `RELEASES.json` and were updated in the same commit: `tests/scripts/fiscal-port-frozen.test.ts` (fixture resets `RELEASES.json` to `{}`; the real-repo case now expects the 1.0.0 entry) and `packages/fiscal-port/tests/package.test.ts` (tests are outside the manifest, digest unchanged). Freeze check after: `the contract record is current and no released file changed`. `jest tests/scripts/fiscal-port`: 5 suites, 59 passed, 1 skipped (pre-existing). No git tag created.
- E7 18.3: `node scripts/export-fiscal-port.mjs --out <tmp>/fiscal-port` -> `wrote 105 files`; `--check` -> `105 files match the sources`, exit 0; `terminal-api/terminal-api.v1.json` present in the export. The delete of the temporary directory was blocked by the environment's destructive-command hook; the directory `.../scratchpad/exp1` is outside the repository and still has to be removed.

### Open questions (copied from E7 design.md)

| Id | Question | Default taken |
|---|---|---|
| OQ-FP-1 | Length of the compatibility window for two majors | Instance configuration, no value in the contract. v1 has one major |
| OQ-FP-2 | Is `signingKey` the sale idempotency key verbatim or a hash of it | Opaque to the port. The derivation is a `pos-core` function (architecture.md, "Notes for the spec writer", item 3) |
| OQ-FP-3 | Port ceilings (1000 lines, 500 and 100 batch sizes, 256 KiB) | Placeholders of A-5 |
| OQ-FP-4 | Retention of key records on an instance | The port requires "not shorter than the terminal in-doubt window". M05 sets the value |
| OQ-FP-5 | Whether a debit note or delivery guide must be issued at checkout | Not in v1 (A-4). Q9 answered only boleta, factura, nota de credito |
| OQ-FP-6 | Whether `receipt` needs a receiver for any Chile case | `requiresReceiver: false` for receipt in the test plug-in. M02 decides for Chile (UNCONFIRMED) |

### Assumptions (copied from E7 design.md)

- A-1. Round 7 decisions (Docker with Node and Express for the local instance, Serverless 3 for the cloud
  instance, no N2, Mexico out of scope) are binding. The port is transport-neutral so neither runtime matters.
- A-2. `architecture.md` says the test signer "recomputes totals independently from the vendored library"
  (risk R-10). `CC_SUIT_MFL` has no dependency on `pos-domain` (it is vendored into POS only), so the signer
  checks the five exact equalities of D4.2 and echoes the computed totals, and the line-level recomputation
  against `pos-domain` is a POS test (P01, P10) that compares its total with the echo. This narrows the
  architecture sentence and is reported. **Accepted by the S-1 review**; P01 and P10 must carry the POS-side comparison with the vendored domain library as a scenario.
- A-3. `signingKey` alphabet and length (16 to 128 characters of `[A-Za-z0-9._:-]`) hold any sensible encoding of
  (terminal id, sequence, UUID): a UUID is 36 characters and a terminal id and sequence fit in the rest.
- A-4. `document.kind` values `receipt`, `invoice`, `credit_note` cover checkout needs of Phase 2 (Document 1,
  Q9: boleta, factura, nota de credito at checkout). The Chile type codes behind them are M02's catalogue.
  A debit note and a delivery guide are not in v1; adding a kind is a major change (closed enum).
- A-5. All Chile tax and SII statements are UNCONFIRMED unless cited. The port states none of them. The numbers
  `1000` lines, `500` reconcile entries, `100` status keys and `262,144` bytes are port ceilings chosen for
  bounded work, labelled placeholders to be revisited with the P23 load numbers (OQ-FP-3). They are not tax
  rules.
- A-6. `docs/pos-platform/04-roadmap.md` row 2S.9 still says N0, N1 and N2. This change follows architecture.md
  (N2 removed) and the doc update list of that file, item 1.

### Needed but not in an S-1 contract (copied from E7 design.md)

1. A way to fetch a document held by another instance or by the central outbox after `KEY_SIGNED_ELSEWHERE`
   (Document 3 section 7.6.3 layer 3). Port v1 gives the instance id and the number, and the terminal can call
   `consult` on that instance if it can reach it. A central retrieval route belongs to E7b or M10.
2. A health or version probe route for failover decisions and for the "update required" display. Not in the
   five operations of Document 3 section 7.2. `UNSUPPORTED_API_VERSION` carries `supportedVersions` as the
   only negotiation channel.
3. Device registration with a one-time code (E1 for the credential, M06 for the route).
4. The tenant configuration of fail-closed (M-4) and of the hold window: the port reads the effect
   (`REGISTRY_UNREACHABLE`) and not the setting.
5. `ai-specs/agents/cc-mfl-agent.md` and the `CLAUDE.md` of `CC_SUIT_MFL` (architecture.md, manifest proposal).
