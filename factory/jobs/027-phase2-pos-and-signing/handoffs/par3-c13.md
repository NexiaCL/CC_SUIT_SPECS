# Handoff par3-c13: closing of P13 (`pos-sync-sale-events-k5`) and P16 (`pos-sync-hint-gateway`)

Date 2026-12-23. Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12` (continuing after the P12 commits; no branch created), base `adac914`, HEAD `6ce2823`. Nothing pushed, nothing merged. `node scripts/check-lane-ownership.mjs L5 --base adac914`: `27 paths checked, 0 outside`, exit 0. `git status` clean. `db:destroy` done (project `par-c13`), no helper process left.

## Done

Commits on `par/c12` after the P12 ones (all carry the Co-Authored-By trailer):

| Hash | Subject |
|---|---|
| `1b7e0ce` | test(sync): check the P01 unknown-code body and share one OutboxStore contract |
| `99dc466` | test(sync): never fetch unmappable rows, keep body strings, empty sync tables after the suites |
| `593ea8f` | test(sync): pin ON CONFLICT of the outbox insert by running the writer twice |
| `a65ce79` | fix(sync): report the backlog age of a tenant whose publisher fails |
| `b87c32b` | docs(sync): document the K5 outbox, relay, retention and the body expectation |
| `522f091` | docs(gateway): write the README and the service rules, pin the store filter of the open connections |
| `6ce2823` | fix(sync): read the pending outbox rows in numeric id order, not by the text of the id |

Specs workspace (uncommitted, as the rules say), inside the two change folders only: `tasks.md` ticked, `design.md` ("Differences found by the build" in both), one scenario and tasks 4.7 and 4.8 added to P13, and reports:

- P13 `reports/`: `2026-12-23-step-5-test-review-and-mutation-check.md` (scenario map, M1 to M4), `step-6-unit-test-and-db-verification.md`, `step-7-real-run-of-the-relay.md`, `step-8-10-documentation-findings-and-lane-gate.md`. Unticked: 0.2, 9.3 (orchestrator confirmation, like 11.4 of P12), 10.2.
- P16 `reports/`: `step-7-test-review-and-mutation-check.md`, `step-8-unit-test-and-db-verification.md`, `step-9-real-run-of-the-gateway.md`, `step-10-12-documentation-findings-and-lane-gate.md`. Unticked: 0.2, 7.2 (see B-1 below), 11.4 (orchestrator), 12.2.
- `openspec status` complete and `openspec validate --type change` valid for both.

## Verified (real runs)

- Unit: `services/sync` 31 suites 335 passed (database project 7 suites 45 passed after the ordering fix); `services/gateway` 18 suites 91 passed; `sync-store-pg` 58; `cloud-kit` 71 passed 1 skipped. Database (`--runInBand`): `services/sync` 7 suites 45; `sync-store-pg` 121; `cloud-kit` 2; `services/gateway` 5 suites 31; root `test:db` 9 suites 52 (reporting load test excluded by instruction).
- `npm run verify` step by step: every step exit 0 except the known red (root `workspaces` and `shared-files`, `store-sqlite` `migrate-kill`, absolute-path `check:shared-drift`) and one new item, `packages/pos-core/src/checkout/catalogue/search.test.ts` (50 ms timing test, 88 to 153 ms at load average 28; not touched by this lane; rerun on a quiet machine).
- P13 real run on the built bundle: 3 sales uploaded through the dev server (3300), replay gives 3 `ALREADY_KNOWN` and still 3 outbox rows; the `k5Relay` function entry without a broker reports `NO_BROKER_ADAPTER` and keeps the events pending; `npm run k5:relay` (log-only) publishes them; a return, an unmappable sale (`MISSING:total`, never published) and an unknown-code scan behave as the spec says; log scan clean; rows restored to the baseline after each group.
- P16 real run on the built bundle (3301): 6 refusals (5 x 401 empty, 1 x 403), header and subprotocol connects, hint on connect, hint pushed by the poller after 484 ms, burst gives one, lower ignored, heartbeat forwarded with the node's own token, TOO_FREQUENT / SCHEMA_INVALID / TOO_LARGE, expiry sweep, make-before-break, two tenants, master down, disconnect, no token text in tables or log; `serverless package --stage local` without credentials, zip listed; access log format has only the five fields; the port conflict message names `GATEWAY_PORT`.

## Findings for the orchestrator

1. **B-1 (P16, OPEN decision)**: the spec says a store above its cap refuses the new connection with 503; the built registry evicts the oldest connection of the store and accepts the new one (real run, cap 3: node 4 got 101, node 1 was closed). Options A (reword the spec to the built behaviour, recommended) and B (implement 503) are in `design.md`. No code or spec text was changed; 7.2 stays open for it.
2. **Two runtime changes in a deployed service**, both must ship with the next `pos-sync` release (this contradicts the "nothing new has to ship" line of the P12 handoff): `a65ce79` (`relay.ts`: the backlog age was `null` for a pass whose publisher failed, the case of the QA function, which has no broker adapter) and `6ce2823` (`pg-outbox-store.ts`: **a real defect**, `fetchPending` selected `outbox_id::text` and ordered by `ORDER BY outbox_id`, which PostgreSQL resolves to the text output column, so the relay read pending rows as text order, `10` before `9`: out-of-order publication and wrong rows in a batch above 100 once ids cross a power of ten; fixed by `ORDER BY k5_outbox.outbox_id`, found through a flaky test and confirmed with the identity restarted at 9; D6 and the spec were already right). All other changes are tests, docs and a conformance helper (`emptySyncTables`).
3. The spec and design edits of P13 (new scenario "Backlog age is logged when the publisher fails", task 4.7, B-1 to B-3) and P16 (B-1 to B-4) need the orchestrator's confirmation that they touch no frozen contract (none does: `contracts/k5` schemas, `contracts/sync-v1`, `vendor/**` untouched); P13 now has B-1 to B-4, tasks 4.7 and 4.8 and one new scenario.
4. The four suites that left rows (P12 handoff) now empty the sync tables in `afterAll`; the database equals its baseline after every suite and after the whole chain.

## Risks and observations

- The one intermittent failure of this session (the PostgreSQL case of the shared outbox-store contract) was explained and fixed: it was the text sort above (`6ce2823`); the contract harness now restarts the identity at 9 so the ordering is tested every run. Other `ORDER BY` of the lane's SQL were checked for the same pattern; none has it.
- The first connection of a store gets the hint twice (connect hint plus first poll): harmless, recorded as B-2.
- The subprotocol token form is proven locally only; it is UNCONFIRMED on API Gateway (needs an AWS spike, not allowed here). The API Gateway management adapter is proven against a stub client only.
- Mutation M4 of P13, M1 of P16 and the text sort (found afterwards) were each pinned by no test before this session; all have one now.
- Throwaway scripts, logs, tokens and keys of the real runs are in the scratchpad (`.../scratchpad/c13/`), outside the repository; they are not needed again.

## How to resume

`export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH COMPOSE_PROJECT_NAME=par-c13`; in the worktree `npm run db:up` and `npm run db:migrate` (through the slot script) for any database test; `npm run db:destroy` at the end. After the orchestrator decides B-1: option A is two paragraphs of `specs/gateway-connections/spec.md` plus the unchanged test; option B is `register` (memory and PostgreSQL stores), `ConnectResponse` and `connect.ts`, with the contract test rewritten first. Then tick 7.2.
