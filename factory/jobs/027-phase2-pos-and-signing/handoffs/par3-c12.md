# Handoff par3-c12: ceremony of P12 (`pos-sync-ingest-service`)

Date 2026-12-23. Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`. Nothing pushed, nothing merged. Ownership `L5 --base adac914`: exit 0 (8 paths checked, 0 outside). `git status` clean.

## Done

Commits on `par/c12` (all carry the Co-Authored-By trailer):

| Hash | Subject |
|---|---|
| `1ef92a0` | test(sync-store-pg): audit only its four tables now that pos_sync holds those of P05 and P13 |
| `072ebe6` | test(sync-store-pg): pin the store check before the receiver and ON CONFLICT of the item insert |
| `a2433de` | test(cloud-kit): read the provenance sources at the recorded commit |
| `dc29e1e` | docs(sync): document cloud-kit, sync-store-pg and the sync ingest routes |
| `91d7726` | docs(cloud-kit): keep the README free of the private-key strings its own test scans for |

Specs workspace (uncommitted, as the rules say), all inside `openspec/changes/pos-sync-ingest-service/`: `tasks.md` (64 boxes ticked; 11.4 and 12.2 open), `design.md` (new section "Differences found by the build" B-1 to B-10, D7 and D8 text), `specs/sync-ingest-http-api/spec.md` (two requirements reworded); `openspec status` 4/4 complete and `openspec validate` valid, and four reports in `reports/`:
`2026-12-23-step-7-test-review-and-mutation-check.md` (7.1 to 7.3, the 77-scenario map, 4 mutations), `2026-12-23-step-8-unit-test-and-db-verification.md`, `2026-12-23-step-9-curl.md`, `2026-12-23-step-10-11-e2e-and-documentation.md`.

## Verified (real runs)

- Unit: cloud-kit 71 passed 1 skipped (provenance hash, passes 3 of 3 with `VENDOR_SIBLINGS_DIR`), sync-store-pg 58, sync 326; root unit 638 passed, 2 failed (known red), 3 skipped; workspace half all green except `store-sqlite` `migrate-kill` (known).
- Database (Docker project `par-c12`): cloud-kit 2, sync-store-pg 121 (conformance 89 of 89), sync 42; root `test:db` 9 suites 52 tests (reporting load test excluded).
- `npm run verify` step by step: everything exit 0 except the root `test:unit` (known red). `check:shared-drift` with absolute sibling paths: `eslint.config.mjs` and `scripts/check-secrets.sh` differ (known red).
- Real run of the esbuild bundle on 127.0.0.1:3300 with tokens of the test issuer helper: 6 routes, 200/400/401/403/404/413/426, `X-Sync-*` and `Cache-Control` headers, log scan clean; 409 does not exist in the contract; `Retry-After` is not emitted by the service (API Gateway).
- Server and JWKS script stopped, `db:destroy` done, nothing of `par-c12` left in docker, ports 3300, 3190, 55435, 56435 free.

## Left to do

- **12.2** `verify:fast` green: stays open for the known red (two root tests on drift of `eslint.config.mjs` and `scripts/check-secrets.sh`, and `store-sqlite` `migrate-kill`): user decisions.
- **11.4** stays unticked: the task ends in a gate of the orchestrator (confirm that the artifact edits touch no frozen contract). The edits B-1 to B-10 are made and recorded and touch none (`contracts/sync-v1`, `vendor/k2` untouched); the orchestrator confirms and ticks it.
- The artifacts edited in the specs workspace are not committed.

## Risks and observations

- Four database suites leave rows behind (`services/sync` `events/k5-chaos.db` 200 items, `events/outbox-writer.db` 1, `sync-store-pg` `layer-proof.db` 55, `timing.db` 100); every suite empties the tables at its start, so it is harmless in a run, but a leftover remains after the last suite. Candidate follow-up: an `afterAll` that empties the tables.
- No code of `services/sync` runtime changed in this session (only tests and docs), so nothing new has to ship with the next release. The service already deployed to QA is as built.
- Mutation check: the store check of the handler and `ON CONFLICT DO NOTHING` of the item insert were pinned by no test (the receiver and the advisory lock hide them); both now have one.
- The spec of D7 said the handler maps a `Retry-After`; no such code exists and none is needed (difference B-4). B-10: a method or path under the `ANY` suspended-sales events that the contract does not define (for example `DELETE`) gets the router's generic 404 `NOT_FOUND` without `apiVersion` and the `X-Sync-*` headers; the spec text and D8 were scoped to the nine contract operations, no code change.
- `pkill -f 'dist/src/local/server.js'` was used to stop the service: the pattern is generic; no other lane runs a dev server on that path to my knowledge (they hold no containers), but it would have stopped one.

## How to resume

`export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH COMPOSE_PROJECT_NAME=par-c12`; in the worktree `npm run db:up` and `npm run db:migrate` (through the slot script) for any database test; `npm run db:destroy` at the end. The throwaway curl scripts live in the scratchpad (`c12/`), outside the repository, with the tokens; they are not needed again.
