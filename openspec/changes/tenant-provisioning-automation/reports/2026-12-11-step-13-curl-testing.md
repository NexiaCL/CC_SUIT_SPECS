# Step 13 Report - Manual Endpoint Testing with curl

- Date: 2026-12-11
- Change: tenant-provisioning-automation
- Agent: Claude Code
- Repo: `CC_SUIT_ADMIN` (branch `feature/tenant-provisioning-automation`)
- Routes: `GET /platform/tenants/{id}/provisioning` and `POST /platform/tenants/{id}/provisioning/retry`

## How it was run

```
# Node 22, local PostgreSQL of the repository (docker compose, --pull never), migrated
npm run build --silent
node --env-file=<env> dist/scripts/dev-server.js        # ADAPTERS=local, PROVISIONING_ENABLED=true, HTTP_PORT=3100
BOOTSTRAP_EMAIL=... BOOTSTRAP_PASSWORD=... node --env-file=<env> dist/scripts/bootstrap-platform-user.js
bash curl-13-1.sh                                         # the script that makes every call below
```

`<env>` is `.env.example` with `PROVISIONING_ENABLED=true` and `ISSUER_KEY_PATH` pointing to a folder outside the
repository (a key file `k1.pem` of an earlier local run was in `.local/issuer-keys` and the new database had no row for
it, so the server refused to start with "The key file already exists"; that file was left as it was).

No worker runs in this scenario: the approval of an activation creates the run in `pending`, which is the state the
routes read. To exercise the retry, the run was set to `failed` with SQL, the way the worker leaves it.

## Results

All 22 calls answered (6 of setup and the 16 checks of the table) what the API reference (`docs/api.md`) promises.

| Route | Case | Expected | Got |
| --- | --- | --- | --- |
| GET | sales reads the run of an approved tenant (11 steps, first `reserve-names`, last `activate`, run `pending`) | 200 | 200 |
| GET | vendor auditor reads it | 200 | 200 |
| GET | no token | 401 `UNAUTHENTICATED` | 401 |
| GET | tenant that does not exist | 404 `RUN_NOT_FOUND` | 404 |
| GET | tenant that was never approved (no run) | 404 `RUN_NOT_FOUND` | 404 |
| GET | id that is not a UUID | 404 `RUN_NOT_FOUND` | 404 |
| POST retry | sales | 403 `FORBIDDEN` | 403 |
| POST retry | vendor auditor | 403 `FORBIDDEN` | 403 |
| POST retry | no token | 401 | 401 |
| POST retry | run still `pending` | 409 `RUN_NOT_FAILED` | 409 |
| POST retry | tenant that does not exist | 404 `RUN_NOT_FOUND` | 404 |
| POST retry | tenant without a run | 404 `RUN_NOT_FOUND` | 404 |
| GET | run forced to `failed` shows `failed`, attempt 1 | 200 | 200 |
| POST retry | support, failed run | 202 `{status: pending, provisioning_queue: queued}` | 202 |
| GET | after the retry the run is `pending` again | 200 | 200 |
| POST retry | a second retry right after | 409 `RUN_NOT_FAILED` | 409 |

The other 6 are the setup calls (3 staff users created 201, two tenants created 201, one activation approved 200
with `provisioning_queue: queued`).

Audit of the tenant after the run: `tenant.created`, `change_request.opened`, `change_request.approved`,
`provisioning.run_started` and `provisioning.run_retried` once each. The refused calls (403, 409) leave no audit row.

## Data restored

The scenario created 3 staff users, 2 tenants, 1 run and their audit rows in the local `cc_admin` database. After it,
the server was stopped and `npm run db:reset` recreated the database from its changelog: `tenant` 0, `platform_user` 0,
`provisioning_run` 0, `plan` 1, `country_profile` 1 (the reference data only, as before). The transcript of the run is
kept with the session; nothing in it holds a secret that is not the throwaway password of the local users.
