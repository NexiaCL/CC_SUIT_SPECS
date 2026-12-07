# Tasks: MFL hot standby (M08)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L13, wave 4. Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-standby/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: this lane has its own compose project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl-standby`, two PostgreSQL containers (ports 55437 and 55438 from variables, `127.0.0.1` only, `mem_limit: 256m`), started and stopped through `scripts/with-docker-slot.sh` (the lane counts as one DB lane, plan section 1); check `lsof -i :55437` and `:55438` first; Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; end with `docker compose -p 027-cc-suit-mfl-standby down -v`; no lockfile commit from the lane.
Key hygiene: replication password, vault sealing keys, certificates and CAFs are generated at run time into a temporary directory removed at the end; never committed or pasted.
Frozen inputs read only: M05, M06, M04, E6, E7b changes by name; `deploy/standby/**` is this lane's. The M06 backend seams must already exist (task 0.3).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L13`) or create `feature/pos-mfl-standby` from the wave base
- [ ] 0.2 Verify `git branch --show-current` and a clean `git status`
- [ ] 0.3 Confirm waves 1 to 3 are merged and `src/backends/` and `host.local.backends`, `host.local.promotion` exist in `services/local-instance` (M06 D8a); if not, stop and report
- [ ] 0.4 Check ports 55437 and 55438 are free; record the Docker memory available (`docker info`) and that no other lane holds both Docker slots

## 1. Replication environment

- [ ] 1.1 Write failing test `deploy/standby/tests/replication.test.ts` (database test, `--runInBand`): after `up`, the replica is in recovery, follows 100 signed documents within 10 seconds, roles and RLS flags equal, ports bound to `127.0.0.1`, other-address connection refused
- [ ] 1.2 Write `deploy/standby/compose.yaml`, `postgresql.primary.conf`, `postgresql.standby.conf`, `pg_hba.conf`, `init/*.sh` (create `mfl_repl`, the slot, `pg_basebackup -R -X stream -S standby_slot`), the secrets mounted from a temporary directory; make 1.1 pass
- [ ] 1.3 Write failing tests: primary independent of the standby (50 documents under 1 second extra), synchronous option blocks at 5 seconds and resumes, slot retains WAL for 60 seconds and 1,000 signatures; implement the `SYNC_REPLICATION` switch; make pass
- [ ] 1.4 Record the container memory with `docker stats --no-stream` during the tests

## 2. Standby role

- [ ] 2.1 Write failing tests for `FileItemStore` (round trip, AAD bound to the item key, moved file fails, 50 seeded kills during a write leave old or new complete values, no marker in clear); implement with temp file, `fsync`, rename
- [ ] 2.2 Write failing tests for `VaultLeaseSink` and the overlap check against leases visible in the replica; implement
- [ ] 2.3 Write failing tests for the extension registration: role standby sets the seams, nothing writes to the replica for 60 seconds (`pg_stat_database` delta), no migration, no relay, no publisher, no lease-need loop; implement the extension
- [ ] 2.4 Write failing tests for reads on the replica (`consult`, blocked `sign` with `LEASE_EXPIRED`, health `degraded`, status `no_lease`, `instance.kind` `standby`); make pass
- [ ] 2.5 Write failing tests for `ReplicationMonitor` and `ReplicationProbe` against the real replica (LSNs, delay, upstream false within 15 seconds after a primary stop, retained values) and the log scan; implement; make pass

## 3. Promotion planner (pure)

- [ ] 3.1 Write failing tests for `planPromotion`: one test per rule (9), several at once, lag with the primary down, determinism over 100 runs
- [ ] 3.2 Implement the planner and the ports `ReplicationProbe`, `PromotionExecutor`, `VersionSource` in `packages/mfl-core/src/standby/` with in-memory fakes; make pass
- [ ] 3.3 Write failing tests for the semantic version compare (1.3.9 below 1.4.0, equal passes, 1.5.0 above, prerelease handling per semver) and the schema id rule; implement; make pass

## 4. Promotion execution and the CLI

- [ ] 4.1 Write failing test for the executor with the real replica: stop the primary hard after 500 signatures, run promote, check the first number is the reserved `first`, all later numbers inside the reserved range, primary's replicated documents consultable, audit events present and chain verifies
- [ ] 4.2 Implement `PgPromotionExecutor` (`pg_promote(wait => true, wait_seconds => 60)`, one transaction to close the old leases as `closed_by_failover` and install the reserved lease, audit events, `promotion.signal()`); a test asserts the canonical schema has no CHECK on `instance_lease.state`; make pass
- [ ] 4.3 Write failing tests for lagging replica (20 missing commits), relay after promotion with the outbox fake (`duplicate` acks), idempotent CLI (second run `NOT_IN_RECOVERY`); make pass
- [ ] 4.4 Write failing tests for forced mode (waivable and non-waivable sets, reason length 10 to 200, `--by`, audit text, no reason exits before touching the database); implement the CLI `standby:status`, `standby:promote`, `standby:switchover-plan`, `standby:rebuild-notes` (no HTTP route)
- [ ] 4.5 Write the static test: the only call site of `pg_promote` is the executor invoked by the CLI command

## 5. Update the standby first, switchover and old primary

- [ ] 5.1 Write failing tests: primary appends `instance.started:<version>` at start (lifecycle hook); `VERSION_OLDER` for 1.3.9 against 1.4.0; the fake additive migration and the `schema:<id>` rule
- [ ] 5.2 Write failing switchover test: drain, lag 0, promote, 100 keys consultable on the new primary, signing from its own range, printed rebuild steps name `pg_basebackup`, the slot and `INSTANCE_ROLE=standby`; implement `standby:switchover-plan`
- [ ] 5.3 Write failing test for the returning old primary (reason `promoted_elsewhere` when the probe sees `standby.promoted`; rebuild as standby clears it); implement
- [ ] 5.4 Write `deploy/standby/README.md` (runbook: build, monitor, promote, forced promote, switchover, rebuild, return of the old primary, update order, synchronous option, memory budget, findings F-1 to F-5)

## 6. Uniqueness run

- [ ] 6.1 Write the harness `tests/standby-run/`: three engines (primary on 55437, replica promoted on 55438, cloud in process with an in-memory store), a seeded scheduler of 10,000 requests with 8 concurrent terminals, the hard stop at request 4,000, the 10 percent cloud share
- [ ] 6.2 Write failing assertions (pairwise distinct numbers, each inside its instance range, standby first is 20,001, none of the standby's in 1 to 20,000) and the seeds 1, 2, 3; write the overlap case (standby lease from 19,000: `LEASE_OVERLAP`, and the bypass build fails on a duplicate number)
- [ ] 6.3 Make them pass; any duplicate is a defect to fix in the product code or the promotion steps, never in the assertion; record per-instance totals, the time from the promote call to the first sign (seconds) and the peak container memory
- [ ] 6.4 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `scripts/check-lane-ownership.mjs L13`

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
- [ ] 8.6 Write the report `openspec/changes/pos-mfl-standby/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the instance processes (primary on 3401, standby on 3411 by variable `STANDBY_INSTANCE_PORT`) and the two PostgreSQL containers. Tokens, proofs and keys are generated at run time and never pasted into the report.

- [ ] 9.1 Start the project through the slot script; start the primary and the standby instance processes with their own sealing keys
- [ ] 9.2 `curl -i http://127.0.0.1:3411/instance/v1/health`: 200 `degraded` with `instance.kind` `standby`; with a terminal token and proof `curl .../instance/v1/status`: blocker `no_lease`; `POST .../fiscal/v1/sign`: `LEASE_EXPIRED`; `POST .../fiscal/v1/consult` for a key signed on the primary: `signed`
- [ ] 9.3 Stop the primary container hard; run `npm run standby:status` then `npm run standby:promote`; `curl -i .../instance/v1/health` on the standby port returns `ok`; `POST .../fiscal/v1/sign` returns the reserved first number; `folio-status` shows the reserved range
- [ ] 9.4 `npm run standby:promote` again: refuses `NOT_IN_RECOVERY`; `npm run standby:promote -- --force` without a reason exits non-zero
- [ ] 9.5 `docker compose -p 027-cc-suit-mfl-standby down -v`; confirm `docker ps -a` and `docker volume ls` list nothing of the project; record commands and statuses with no token, key or password text

## 10. E2E Testing with Playwright MCP

- [ ] 10.1 Record N/A: no user interface in this change (the console has no promotion action, finding F-1)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Update `deploy/standby/README.md` (runbook) and `services/local-instance/src/extensions/standby/README.md` with commands copy-pasted from a green run
- [ ] 11.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 11.3 Run `openspec validate pos-mfl-standby --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
