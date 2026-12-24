# Handoff par2-p15 (P15 `pos-branch-server-sync-relay`, sections 0 to 8)

Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/p15/CC_SUIT_POS`, branch `par/p15`, base `6c923bb`. Nothing pushed, nothing merged. Ownership `L10` passes (104 paths, 0 outside). Report: `openspec/changes/pos-branch-server-sync-relay/reports/2026-12-22-step-8-unit-test-and-db-verification.md`.

## Done
- Sections 0 (except 0.2), 1, 2, 3, 4, 5, 6, 7 and 8.1, 8.2, 8.4, 8.5, 8.6 ticked in `tasks.md` (53 lines).
- Commits (oldest first, 9): `444d9dd` TLS modes, pin, runtime registry, relay configuration; `1ec8515` the 15 changesets and database tests; `d3c23db` LAN authentication, device keys, origin allow-list; `55c4b11` branch receiver, recall, cloud mark, relay worker; `0878d66` identity, token manager, relay tests; `5e3a981` K4 relay, config relay, routes, composition; `127253a` jti test; `90fcf01` image bundle; `4fa71ac` L4 layer proof and revocation cache drop.
- **`90fcf01` has no `Co-Authored-By` trailer**: `git commit --amend` was refused by the safety hook (four attempts with facts, rollback and instruction stated) and was not worked around. The orchestrator should amend it, or accept it, when merging.
- Layout: `src/lan/*` (proof, auth, revocation cache, device keys, CORS, raw-body wrapper), `src/db/*` (one file per store, all SQL; `pg` stays out of the other folders), `src/sync/compose.ts` (the P12 receiver in role BRANCH plus the cloud mark and the confirmation relay row), `src/extensions/{lan,sync}.ts` and `feed/`, `config/`, `relay/` (builder, worker, status), `src/identity/*`, `src/compose.ts` (the runtime of the process), `src/main.ts`, `src/start.ts`, `src/transport.ts`.
- Tests: unit project 172, database project 168 (the sync-v1 suite in role BRANCH with its chaos block, and the L4 layer proof), 0 skipped.

## Verified
`typecheck`, `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:i18n`, `check:image` (after the change), ownership `L10`, three mutations (report). `pos_branch` equals its baseline after all runs; `db:destroy` left no container, volume or image.

## Left to do
- 0.2, 8.3, 8.7 (reasons in the report). 9 to 12 are the later session (curl, docs, lane gate). P17 continues this branch: do not start it before the orchestrator merges.
- The orchestrator must update the root test `tests/db/migrate.db.test.ts` (expects 1 changeset for the branch-server probe, now 16) and look at `tests/db/changelog-roles.db.test.ts` (sync, 12 vs 15, untouched here).
- Section 11.3 inputs: the terminal LAN base URL (F-4) and the pin are not stored by any frozen input; `check:image` stays plain HTTP.

## Decisions and spec edits (artifacts edited first, CLAUDE.md section 7)
- D12 and the database spec: the shared DDL copy uses three replacements (`pos_sync_app`, `${appRole}`, `${migratorRole}`) because P12 files now use Liquibase placeholders that the E3 master of the branch does not define; the master is not edited.
- D8 and the cloud-relay spec, new finding F-10: the relay row of a gap confirmation is written right after P12 commits the confirmation, in its own transaction (P12 has no hook inside it); a resend inserts it. A hook `onConfirmed` in P12 would restore one transaction.
- 8.1 ran in project `par-p15` (lane brief), not `027-cc-suit-pos`.
- New configuration names not in the spec: `ADAPTERS` (cloud-kit stage name for the JWKS url rule, default `aws`), `BRANCH_DB_POOL_MAX`, `BRANCH_DB_PORT`.

- The root `npm run test:db` (and so `verify`) does not run the 168 branch database tests: the root jest `testMatch` covers only the root `src`, `tests` and `test-support`. The lane gate must run them from the workspace, as in "How to resume".
- Task 11.4 awaits the orchestrator: finding F-10 weakens "same transaction" to "own transaction" for the confirmation relay row (spec and design were edited after the code, when the build met the P12 limit).
- The revocation cache is dropped when the config puller applies a list, so a revoked device is refused by the list (step 3) before the key lookup; the registered key of a revoked node is removed in the same transaction.
- The image fetches `esbuild@0.28.1` with `npx --yes` at build time (no lockfile integrity check): the orchestrator decides (see the report, first section).

## Risks
- The image is now built with `npx --yes esbuild@0.28.1` inside Docker (network at build time like `npm ci`); `Dockerfile.dockerignore` keeps `vendor/` in the context for the bundle only. The libraries stay external (the image scan flags key strings in bundled libraries). `jose` is ESM only: the service relies on `require` of ES modules of Node 22.12 and later (the image is 22.22.3); in tests `jose` is transformed by `jest.config.cjs`.
- The raw body layer (`withRawBody`) sits outside `server.ts` so the proof can bind the exact bytes; every route except `/healthz` passes the authentication chain, the unknown routes of an authenticated caller keep the JSON 404 of the shell.
- `COMPOSE_PROJECT_NAME` must be set for every Docker command; two lanes with the same default name would share a volume.
- The relay row insert for confirmations is not in the confirmation transaction (F-10).
- Scenario "Miss with the master down within 2,200 ms" is proved by the timeout of the HTTP client and the 2,000 ms argument, not by a wall-clock run of the whole route.
- The composition (`src/compose.ts`) is proved in-process with fake fetch; the first real run (identity file, TLS, curl) is section 9.

## How to resume
`cd` to the worktree, `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH COMPOSE_PROJECT_NAME=par-p15`, `bash scripts/with-docker-slot.sh npm run db:up`, `bash scripts/with-docker-slot.sh bash scripts/db-migrate.sh branch-server`, then from `services/branch-server`: `npx jest --selectProjects unit`, `bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand --forceExit`. Finish with `npm run db:destroy`. `grep -n '^- \[ \]' tasks.md` lists what is left.
