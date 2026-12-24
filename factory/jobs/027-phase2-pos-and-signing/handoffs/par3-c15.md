# Handoff par3-c15 (ceremony of P15 `pos-branch-server-sync-relay` and P17 `pos-branch-server-hint-heartbeat`, the real run)

Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c15/CC_SUIT_POS`, branch `par/c15`, base `adac914`. Nothing pushed, nothing merged. Ownership `L10` with `--base adac914`: exit 0, 2 paths, 0 outside. `git status` clean. Containers of `par-c15` destroyed (no container, volume or network left), ports 3303, 3391, 3392, 55435 free, no process left.

## Done
- Commits (2, both with the `Co-Authored-By` trailer): `438c951` docs (README and `docs/lan-api.md` of the service), `e2c410d` docs (table fix). No code change: the server behaved as its specs say on every route.
- Reports written (no commit in the specs workspace, as the rules say):
  - P15 `openspec/changes/pos-branch-server-sync-relay/reports/`: `2026-12-23-step-8-broader-suite.md`, `2026-12-23-step-9-curl.md`, `2026-12-23-step-11-docs-and-gate.md`.
  - P17 `openspec/changes/pos-branch-server-hint-heartbeat/reports/`: `2026-12-23-step-7-broader-suite.md`, `2026-12-23-step-8-curl.md`, `2026-12-23-step-10-docs-and-gate.md`.
- Ticked in P15 `tasks.md`: 8.3, 8.7, 9.1 to 9.5, 10.1 (N/A with reason), 11.1, 11.2, 11.3, 11.5, 12.1. P17: 7.3, 7.7, 8.1 to 8.5, 9.1 (N/A), 10.1, 10.2, 10.3, 10.5, 11.1.
- The real run: the built bundle (esbuild 0.28.1 from the repo, the Dockerfile flags, `services/branch-server/dist`, git-ignored) on 3303 over HTTPS with a generated certificate, curl with `--cacert` and `--pinnedpubkey`, a fake cloud, master and gateway in one scratch process, database `pos_branch` in Docker project `par-c15`. 17 LAN routes plus the authentication chain (replay, stale proof, binding) and 100 simultaneous long polls were exercised; 4 hints measured end to end on the loopback (`hintToPullMs` 5 to 6, `pullToApplyMs` 14 to 36).
- Tests of the lane: branch-server unit 34 suites, 359 tests; database project 10 suites, 172 tests; 0 skipped. Root `test:db` 9 suites, 52 tests. terminal 53 files, 508 tests.

## Left open (named, with reasons)
- **P15 0.2, 12.2 and P17 0.2, 11.2** (`verify:fast` green): the root `test:unit` has the two known red suites (`tests/scaffold/workspaces.test.ts` looks for `../CC_SUIT_MAESTRA/.nvmrc`; `tests/shared/shared-files.test.ts` is the real drift of `eslint.config.mjs` and `scripts/check-secrets.sh`, a user decision, shared-files design D1). Every other step passes. The lockfile red of P17 is gone.
- **P15 11.4 and P17 10.4**: awaiting the orchestrator's confirmation that the run 2 spec edits (F-10 wording, scenario "Handles") touch no frozen contract. No new difference found.
- `check:image` was run and passed (16 s, `check-image: ok`); the image, container, volume and network are gone.
- **`packages/store-sqlite` `tests/crash/migrate-kill.test.ts`** fails here (two extra index names in the object list of "run 0"); P17 already reported it; outside both changes. The `test:unit` script of that package chains `test:crash` first with `&&`, so its unit project (42 suites, 366 tests, green) must be run by hand.
- **F-10 decision** (asked, not changed): hook `onConfirmed(tx, ...)` in the P12 receiver versus accept "own transaction". Text in the service README and `step-11` report.

## Findings (none a defect of the server)
1. The brief and the task text ask for "403 with a token of another tenant or store"; design D3 says uniform 401 (internal `TOKEN_INVALID` for tenant and node type, `WRONG_STORE` for store). Real 403s: `STORE_MISMATCH`, `FORBIDDEN`, `CREDENTIAL_MISMATCH`. Recorded, no change. Maybe the task wording of the template should change.
2. 403 answers of the feed and config routes carry no `Cache-Control: no-store` (401 and 200 do). Observation only.
3. The root `npm run test:unit` chains the workspace suites after the root jest with `&&`, so one root red hides every workspace result. The ceremony ran them separately.

## Not exercised in the real run (covered only by unit and acceptance tests of run 2)
Master down (503 `UPSTREAM_UNAVAILABLE`), cloud down (queue grows, backoff), 426, 413 and `REJECTED` answers of the cloud to the relay, the HTTP fallback of the own heartbeat with the socket down, the socket rotation at `exp - 60 s`, `X-K9-Clock-Basis: branch`, `X-Branch-Cloud-Link: down`. To exercise them a next run needs fakes in separate processes that can be stopped on their own (the scratch fakes shared one process with the JWKS and the gateway).

## How to resume or repeat
The scratch harness is not in the repository (scratchpad of the session): a Node script bundled with esbuild that serves the fakes and makes tokens and proofs, plus a `lan.sh` curl wrapper. To redo the run: `cd` to the worktree, `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH COMPOSE_PROJECT_NAME=par-c15`, `bash scripts/with-docker-slot.sh npm run db:up`, `bash scripts/with-docker-slot.sh bash scripts/db-migrate.sh branch-server`, bundle with the command in `services/branch-server/README.md` ("Run"), start the fakes and the server with `ADAPTERS=local`, the variables of the README table and a test certificate; finish with `npm run db:destroy`. Traps seen: the `rm -rf` and `git commit -c core.hooksPath=...` forms are blocked by hooks (do not bypass); `bundle` the harness with `--define:__dirname=...` because the test support reads fixtures relative to `__dirname`; curl with SecureTransport accepts `--cacert` for the self-signed leaf and `--pinnedpubkey sha256//<standard base64 with padding>`.
