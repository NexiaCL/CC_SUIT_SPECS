# M04 step 10: manual endpoint testing with curl (MFL run 3, lane l4c)

Dev server: the real `createRouterFromConfig` and `createDevServer` of `services/fiscal-config`, bundled from the worktree into a scratch folder outside the repository (the repository has no TypeScript runner, as in the M03 step-10 report), on `127.0.0.1:3400`, against `mfl_fiscal` of Docker project `mfl3-l4c` (Postgres 55443) as `mfl_fiscal_app`. A local JWKS server on `127.0.0.1:3999` served the key of a run-time test issuer; the driver wrote four tokens into 0600 files (fiscal-admin and auditor of tenant `...0001`, fiscal-admin of tenant `...0002`, and a service credential of audience `mfl-fiscal-config`, subject kind `outbox`, scope `fiscal.ledger.write`). The shell read them into variables and never printed them. The service credential was minted by the same `mintInstanceCredential` function the CLI wraps, inside the driver (deviation from "minted by the CLI": the CLI needs a private key in the environment or on disk, and none was written). Ports 3400 and 3999 were free before the run. The server was stopped by PID, the token folder was deleted, no process was killed by name.

Task 10.1: the driver replayed the golden `tenant-activated` event (`vendor/k1/.../tenant-activated.json`) through `handleK1Batch`: `applied,applied` (tenant `...0001` as in the file, tenant `...0002` the same event with another tenant id and event id). The `cloud` instance rows came from the activation hook. Three lease instances were inserted with `psql` as superuser because no console operation creates an instance (M12).

Results (ids and correlation ids are run-time values; no token, key, passphrase or file content appears):

| Task | Request | Status | Notes |
|---|---|---|---|
| 10.1 | `GET /health` | 200 | `{"status":"ok"}`, `cache-control: no-store` |
| 10.2 | `POST /v1/legal-entities` (admin, `Idempotency-Key`) | 201 | `ETag: "1"`, six issuer fields |
| 10.2 | same key, same body | 201 | `Idempotency-Replayed: true`, same body, no second row |
| 10.2 | same key, other body | 409 | `IDEMPOTENCY_KEY_REUSED` |
| 10.2 | `GET /v1/legal-entities/{id}` | 200 | `ETag: "1"` |
| 10.2 | `PATCH` with `If-Match: "7"` | 412 | `PRECONDITION_FAILED`, `details.currentVersion` |
| 10.2 | `PATCH` with no `If-Match` | 428 | `PRECONDITION_REQUIRED` |
| 10.2 | `PATCH` with `If-Match: "1"` | 200 | `ETag: "2"` |
| 10.2 | `PUT /v1/stores/{id}/legal-entity` with `If-Match: "0"` | 200 | `ETag: "1"` |
| 10.3 | `POST .../certificates` (admin, seeded PKCS#12 generated at run time) | 201 | `ETag: "1"`, state `pending` |
| 10.3 | `POST .../cafs` (admin, seeded CAF generated at run time, `FA` set to the run date) | 201 | `ETag: "1"`, range 1 to 1,000 |
| 10.3 | both imports with the auditor token | 403 | `FORBIDDEN` with `details.permission` |
| 10.3 | `GET` list and get of certificates and CAFs, scanned for the passphrase, `pkcs12Base64`, `cafXmlBase64`, `RSASK` and `PRIVATE KEY` | 200 | no marker found |
| 10.3 | temporary folder with the two request bodies | | removed (checked) |
| 10.4 | `POST /v1/leases` three times (three instances) | 201 each | ranges 1 to 100, 101 to 200, 201 to 300 |
| 10.4 | `GET /v1/ledger/summary?cafId=` | 200 | `byState` sums to 1,000 |
| 10.4 | `POST /v1/ledger/annulments`, ranges 50 (leased) and 900 to 901 (free) | 409 | `LEDGER_STATE_CONFLICT`; `ledger_entry` rows after: 0 (all or nothing) |
| 10.4 | `GET /v1/alerts` | 200 | empty list |
| 10.4 | `POST /v1/ledger/events` (outbox credential) | 200 | `applied` |
| 10.4 | same body again | 200 | `duplicate` |
| 10.4 | same body with a user token | 401 | `UNAUTHENTICATED` |
| 10.4 | auditor: `GET /v1/leases` / `POST /v1/leases` | 200 / 403 | |
| 10.5 | token of tenant `...0002`: `GET` entity, certificate, CAF, lease | 404 each | `NOT_FOUND` |
| 10.5 | same token: `GET` store binding, `GET` entity list | 200 | unbound (`version` 0) and an empty list: tenant `...0002` has no data |

Audit rows of tenant `...0001` after the run, in order: `createLegalEntity updateLegalEntity bindStoreToLegalEntity importCertificate importCaf grantLease grantLease grantLease`.

A first pass of this recipe found a real mistake of the recipe, not of the service: the seeded CAF carries the authorization date 2026-01-02, so the service refused it as `CAF_EXPIRED` (six months, `[V S-SII-14]`) on the real clock, and every later step followed from that. The CAF body was regenerated with the date of the run and the whole recipe was run again from an empty database; the table above is the second run.

Finding of the curl run, fixed in the same lane: the first full pass granted a lease with `expiresAt` in 2020 and got 201. A lease that is expired when issued holds its range until an administrator annuls the numbers, and annulled numbers are reported to the authority, so this wastes folios. D5 and the spec "Expiry in the past" were updated first, the grant now answers 422 `VALIDATION_FAILED` with pointer `/expiresAt` and writes nothing, and the whole recipe was run again from an empty database against the fixed build (the table above is that run; the statuses were the same, plus the row below).

| 10.4 | `POST /v1/leases` with `expiresAt` 2020-01-01 | 422 | `VALIDATION_FAILED`, `/expiresAt`, rule `future`; lease count unchanged (3) |

Task 6.4 entry point (not a curl step, run against the same database): the first lease was aged with `psql` as superuser (`expires_at` one hour in the past, simulating the passage of time), then `npm run leases:evaluate` with the `DB_*` and `DB_JOB_*` variables set printed `leases:evaluate tenants=2 expired=1 failed=0` and exited 0 (leases: 3 active before, 2 active and 1 expired after); a second run printed `tenants=2 expired=0 failed=0`, exit 0, nothing changed; with `DB_JOB_USER` unset it printed `leases:evaluate failed: DB_JOB_USER is required` and exited 1. The open alerts after the run were `certificate_expiring` (the seeded certificate ends 2027-01-01) and `unused_balance_at_expiry`.

Task 10.6: after the run the 15 tables were emptied as superuser (`TRUNCATE` of the harness list); the counts of `tenant_state`, `legal_entity`, `lease` and `fiscal_audit` were 0.
