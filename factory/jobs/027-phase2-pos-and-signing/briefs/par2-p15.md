# Lane par2-p15: branch server sync relay (P15, `pos-branch-server-sync-relay`), the only lane with a database

Worktree `.../par/p15/CC_SUIT_POS`, branch `par/p15`. Ownership lane `L10`: `services/branch-server/**` only.

| Session | tasks.md sections | Note |
|---|---|---|
| S1 (now) | 0 to 8 (configuration, TLS, database folder with failing DB test first, LAN authentication, ingest and recall, cloud relay, feed and config relay, unit-test review, run tests and verify the database state) | about 55 open lines |
| later | 9 to 12 (curl, docs, lane gate) | not now |

Frozen inputs: P12 `pos-sync-ingest-service` and the upload contract (`contracts/sync-v1`), the K9 simulator vendored from TENANT_ADMIN, the gateway of P16 and the sync client of P14 are all already in the base. The database is Postgres in Docker, database `pos_branch`; every database group is written test first (failing DB test, then changeset, then harness registration). Docker: `export COMPOSE_PROJECT_NAME=par-p15`, `bash scripts/with-docker-slot.sh npm run db:up`, tear down with `db:destroy`; the state of the database after the runs must equal the baseline of section 8.1 (record it).

Done when: sections 0 to 8 ticked (or each unticked line named with its reason), database tests green `--runInBand`, typecheck and lint of `services/branch-server` clean, ownership check `L10`. P17 (`pos-branch-server-hint-heartbeat`) continues this same branch afterwards: do not start it.
