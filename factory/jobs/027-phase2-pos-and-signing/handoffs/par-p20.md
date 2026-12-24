# Handoff par-p20: cloud reporting (`pos-cloud-reporting`)

Worktree `.factory-worktrees/par/p20/CC_SUIT_POS`, branch `par/p20`, HEAD `b3386b4`, 6 commits, clean. Owned paths: `services/reporting/**`, `services/sync/db/changelog/reporting/**`. Ownership check `L17`: 61 paths, 0 outside. Docker: no container, no volume left (`db:destroy` ran).

## Done
Sections 0 to 3 and 4 except 4.5: the three views (`d794999`), report queries (`3996a69`), fiscal reports over a fake outbox (`c528809`), the service, authentication and packaging draft (`a01d80a`, saved by the orchestrator when the lane was stopped), then verified and corrected (`9c63841`: the local server answers a bare 500 and keeps serving, `!dist/src/local/**` in the package patterns, `REPORTING_PORT` in `.env.example`; `b3386b4`: one `internalError()` helper). Ticked: 0.2, 4.1 to 4.4, 4.6.

## Verified (by the agent)
Unit `@cc-suit/reporting`: 14 suites, 151 tests. Database `--runInBand` without the load test: 9 suites, 82 tests. Mutation checks: removing the role check and the `Cache-Control` header failed 12 route tests; removing the read-only option failed the 6 pool tests. `serverless package --stage local` with no AWS credentials gives a 4-file zip. Database state after equals before (14 tables, 3 views, roles, row counts).

## Blocked: 4.5, the load test
Every exactness check passes (124 rows, totals equal the generator's, the plan is recorded) but the 2,000 ms limit fails: 178,229 ms under a load average near 45, and about 51 s for the rows query alone on a quieter machine. Cause: the guarded date regex (about 4.2 s per scan of 372,000 rows) and the second read of `sync_item` by `v_sale_tender_fact`. Finding F-7 is in `design.md`; 4.5 is marked blocked in `tasks.md`. Options: add a stored `completed_at` column to `sync_item` (a P12 table, outside L17, so it needs the P12 owner and a changeset), rewrite the views, or change the placeholder limit of D8 (a business decision: the dashboard figures for a customer).

## Left to do
4.5 once decided. Sections 5 to 10 (ceremony: review of tests, database state, curl of every route with a `tenant_admin` token, docs, lane gate). Business inputs still open: the timezone default (OQ-P20-1, today `UTC`; `America/Santiago` for Chilean customers) and the report roles (OQ-P20-2).

## Risks and notes
`eslint src` inside the workspace fails on the `pg` import in `src/db` because the root override resolves relative to the root; root lint passes. The generated `dist` and `.serverless` folders of the services were deleted by the agent because root lint was failing on them (git-ignored).

## Resume
Docker needed: `export COMPOSE_PROJECT_NAME=par-p20`, `bash scripts/with-docker-slot.sh npm run db:up`, ports 55435 and 56435 free, `db:destroy` at the end. One POS database lane at a time.
