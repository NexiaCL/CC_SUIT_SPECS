# Lane par-p20: cloud reporting (P20, `pos-cloud-reporting`), the only lane with a database

Worktree `.../par/p20/CC_SUIT_POS`, branch `par/p20`. Owned paths (lane L17): `services/reporting/**`, `services/sync/db/changelog/reporting/**`.

| Session | tasks.md sections of `openspec/changes/pos-cloud-reporting` | Open lines |
|---|---|---|
| S1 | 0 to 4 (views with their DB tests and changesets, report queries, fiscal reports, service, authentication, packaging) | about 28 |
| later | 5 to 10 (ceremony: database state, curl, docs) | not now |

Frozen inputs: P12 `pos-sync-ingest-service` (tables `sync_item`, `sync_terminal`, `sync_gap`, `sync_alert`, `cloud-kit`), the OpenAPI of the MFL outbox (E7b) for the fiscal reports: the service behind it (M09) is not built, so test against the contract with a fake. Defaults of OQ-P20-1 to OQ-P20-5 in `design.md` (timezone is a query parameter, default `UTC`).

Docker: `export COMPOSE_PROJECT_NAME=par-p20`, `bash scripts/with-docker-slot.sh npm run db:up`, tear down with `db:destroy`; Postgres 6 GB machine, nothing else runs a container. Done when: sections 0 to 4 ticked, database tests green `--runInBand`, the database state after equals the baseline, ownership check with `L17`.
