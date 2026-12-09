# Lane 0A gate report (job 027a-wave0-pos-skeleton), 2026-12-09

Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027a-wave0-pos-skeleton/CC_SUIT_POS`, branch `factory/027a-wave0-pos-skeleton`, `COMPOSE_PROJECT_NAME=027a-pos`, Node 22.22.3, `VENDOR_SIBLINGS_DIR` set. Logs: `.factory-worktrees/027a-wave0-pos-skeleton/logs/` (gate-verify.log, gate-build.log, db-before/after/final.txt, mut.sh). Left to the orchestrator: E3 s17, E4 s22, E5 s18. No tag.

## 1. Full verify and database state
- Baseline after `db:up` + `db:migrate` (slot script): databases `pos_branch,pos_gateway,pos_sync,postgres`; roles `pos_branch_app,pos_gateway_app,pos_migrator,pos_sync_app,postgres`; user tables in the three databases: only `databasechangelog` and `databasechangeloglock`.
- `npm run verify` (verify:fast, terminal:build, check:terminal-build, check:image, test:db): rc 0, 437 s. Root unit 55 suites, 634 passed, 0 skipped; check:ownership 2 suites 133 passed; check:vectors 4 suites 18 passed, 59 vectors, 0 changed; workspaces: cloud-kit 1/1, device-ports 10 suites 113, fiscal-client 1/1, pos-core 1/1, replica-client 1/1, store-ports 23 suites 236, store-sqlite 6 suites 54 (+ check:store-migrations), sync-core 36 suites 473, sync-store-pg 1/1, branch-server 5 suites 24, gateway 2/2, reporting 2/2, sync 2/2; terminal (Vitest via `ng test`) 7 files 32 tests; check-image ok (port 3303, user 10001, no source, no .env, no vendor, no signing package, no secret pattern); db tests 8 suites 51 passed. Vendor: pos-domain 77 files, k4 14, k9 37, fiscal-port and k2 pending (A-20).
- After the DB tests and again after the curl run: `diff` against the baseline is empty (DB_UNCHANGED, DB_UNCHANGED_FINAL); `git status` clean. Postgres 46 MiB, PgBouncer 8 MiB at rest. The Liquibase peak was NOT measured at the gate (E3 13.6 asks for it; migrates exited 0, the oom test passes).
- Inside `verify` the drift step prints "not found, skipped" three times (relative paths in a worktree); the real check is item 3.
- Teardown: `db:destroy` rc 0, image `cc-suit-pos-branch-server:local` (172 MB) removed; no container, volume, network or image of `027a`; two containers of other lanes were running and untouched. `with-docker-slot.sh` SHA-256 `908d6d8d2d396469...`.

## 2. Placeholders
`rg -n 'pending-step|implemented in E' package.json` prints nothing (rc 1).

## 3. Shared drift (absolute paths)
`identical to .../CC_SUIT_MAESTRA`, `.../CC_SUIT_ADMIN`, `.../CC_SUIT_TENANT_ADMIN`; rc 0; no "skipped". `check-lane-ownership.mjs 0A --base main`: 852 paths checked, 0 outside.

## 4. Terminal build
`npm run terminal:build` rc 0 (initial total 238.19 kB raw, 66.78 kB transfer; `apply-csp: CSP_CONNECT_ORIGINS is not set, the local origins stay`), `check-terminal-build: ok (policy present, no cost markers, no conformance mutants)`, `check-no-mutants-in-bundle: ok (no conformance mutant in the bundle)` on the real `apps/terminal/dist`.

## 5. Spec ids with the specifications present
The brief said `SPEC_ROOT=.../openspec/changes`. That value FAILS (ENOENT on `.../openspec/changes/openspec/changes/pos-sync-upload-contract/specs` and on `docs/pos-platform/02-technical-architecture.md`): the tests expect the workspace root. With `SPEC_ROOT=/Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_SPECS`: `spec-ids.test.ts` and `layer-registry.test.ts` 2 suites, 13 tests passed (the ids of the suite equal the bracketed scenarios of the six specifications; the layer text equals section 6.10). E4 has no `SPEC_ROOT` check (only the two sync-core tests read it).

## 6. curl
Branch-server image through `scripts/compose.sh --profile branch up -d --build --wait` (slot script), `127.0.0.1:3303`: `GET /healthz` 200 `{"status":"ok"}`; `GET /nope` 404 `{"error":"NOT_FOUND"}`; `POST /healthz` 404 `{"error":"NOT_FOUND"}` (no stack). `curl --max-time 3 http://172.16.1.29:3303/healthz` (en0): rc 7, refused (loopback bind only). Container stopped and removed. E3 15.2: production build served statically on 127.0.0.1:4203, `grep -c 'Content-Security-Policy'` prints `1`; stopped, port free. (`scripts/terminal-serve.mjs` is `ng serve`; the static serve was used because the CSP is applied at build time.) Service stubs `GET /health`: N/A, no local server (unit tests only). E4, E5: no endpoint (their curl is the branch `/healthz` above).

## 7. Mutation spot checks (each restored from a copy; `git status` clean after)
| Change | Mutation | Detected by | Result |
|---|---|---|---|
| E3 | one leading space in `tsconfig.base.json` (shared) | `check-shared-drift.sh`: manifest stale for `tsconfig.base.json` | rc 1 |
| E3 | `export` to `export  ` in `vendor/k4/src/feed/canonical.ts` | `check-vendor-drift.sh`: "integrity (content differs from VENDOR_MANIFEST.sha256)" | rc 1 |
| E3 | `ownership.json` `apps/terminal/**` to `apps/terminal/*` | `tests/ownership/ownership.test.ts`: 3 failed ("0A owns apps/terminal/src/app/...") | detected |
| E3 | `ports.json` 55435 to 55436 | `tests/docker` ports and compose-config: 5 failed | detected |
| E4 | rollback removed (`working = this.backing.data`) | store conformance: 7 failed (transactions.nested-transaction, sale.crash-between-sequence-and-sale, ...) | detected |
| E4 | `putIfNewer` `<=` to `<` | replica.newer-applies-equal-and-older-are-stale | 1 failed |
| E4 | purge `ackLevel === 2` to `>= 1` | upload-queue.purge-keeps-unacknowledged-entries | 1 failed |
| E5 | row 3 answers `ALREADY_KNOWN` | 12 failed (matrix.both-rows-apply-row-3-wins, alert.*, ...) | detected |
| E5 | gap rule `>` to `>=` | 56 failed (chaos.*, ...) | detected |
| E5 | branch returns level 2 | 15 failed (ack.branch-answers-level-1, ...) | detected |
| E5 | tenant dropped (one shared state) | 8 failed (isolation.*, recall.same-sale-id-in-two-tenants) | detected |
Counts: E4 104 tests per run, 7 of 7 store mutants and 2 of 2 device mutants caught, 9 device contract suites; E5 203 tests (cloud and branch roles), 8 of 8 mutants, 20 chaos seeds, kill-at-every-await sweep green (the number of await points is kept in `killSweepStats` but is not printed by any test; not reported). Conformance run times 14 to 18 s.

## 8. Flaky tests
Timeouts raised: `packages/store-ports/src/fakes/harness.test.ts` `jest.setTimeout(60_000)`; `tests/docker/with-docker-slot.test.ts` timing bound +10 s, test timeouts 60 s, spawn timeout 60 s. Three runs each: with-docker-slot 7/7 three times; harness 9/9 three times. Commit `c9f2ced`. (Note: `jest --testPathPattern` after `--selectProjects` ran the whole project in this repo; `--runTestsByPath` runs one file.)

## 9. Documentation (once for E3, E4, E5)
- Written: `packages/device-ports/README.md` (was the E3 stub text), `CLAUDE.md` two paragraphs under Workspace layout (persistence through `store-ports`/`device-ports`; sync wire contract `contracts/sync-v1`, `runSyncConformance`, key `kind:terminalId:sequence:uuid`, a relay never creates a key). Tests `tests/docs` 21 passed, lint, check:secrets, `check-lane-ownership 0A` ok. Commit `ba8b27b`.
- Confirmed unchanged and current: `docs/dev-environment.md`, `docs/docker-slots.md`, `docs/terminal-ui-kit.md`, `docs/onboarding-lanes.md`, READMEs of store-ports, store-sqlite, sync-core, `contracts/sync-v1/README.md`.
- `design.md` of the three changes got a "Lane gate findings" section.
- Scenario maps (script outside the repo, word overlap and test id): `openspec/changes/<change>/reports/2026-12-09-lane-0A-scenario-map.md`: E3 174 scenarios, 60 weak, 0 none; E4 200, 17 weak, 0 none after one hand fix; E5 181, 13 weak, 0 none after one hand fix. A candidate is evidence of coverage, not proof that each THEN is asserted. No test added; none found missing.
- E3 16.3 needed but not in an S-1 contract: none (OQ-E3-4 and OQ-E3-1 are local). Open items of E3 for the orchestrator: Capacitor 8 pin (Node 22), OQ-E3-3 (Liquibase peak never measured), OQ-E3-5.
- E4 21.4: `KeyStorePort` signing operations (ES256, resolved by A-5 and E1 D3), device credential fields (E1 D2, D4, D13), items 3 to 10 of the design list resolved by amendments A-3 to A-10; build order E3, E4, E5 (OQ-E4-7 closed).
- E5 17.3, the 8 findings: (1) per-key ack has no K9 carrier, resolved by the status query (route 2); (2) no terminal to store registry, bind at first accepted item, P12 may tighten; (3) event log keys for non-sale kinds, P09 and P24 write the event log entry; (4) fiscal key derivation, E7 owns the format; (5) LAN authentication resolved by E1 D13; (6) alert destination, `AlertSink` port, P12 decides; (7) E4 queue semantics at level 1, resolved in E4; (8) subpath aliases, resolved in E3 (barrel re-export). E5 17.4: OQ-E5-1, the specification table 6.3 has five rows, the plan says six; five rows plus the high-water-mark counter rule as row 6 (accepted by S-1 review); build order E3, E4, E5.

## Playwright
N/A: E3 15.1 (no user workflow, every route is an empty stub), E4 20.1 (no workflow yet), E5 16.1 (no UI changed). Specs come in wave 6.

## Commits
Worktree: `c9f2ced` (flaky timeouts), `ba8b27b` (README and CLAUDE.md). Specs workspace: this report, design notes, scenario maps and ticks of the three change folders.
