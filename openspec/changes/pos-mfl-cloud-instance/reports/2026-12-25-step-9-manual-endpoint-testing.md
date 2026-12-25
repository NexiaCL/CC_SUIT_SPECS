# Step 9: manual endpoint testing with curl (MFL run 7, lane l11)

Date: 2026-12-25. Worktree `.factory-worktrees/mfl7/l11/CC_SUIT_MFL`, branch `mfl7/l11`. Docker project `mfl7-l11` (PostgreSQL 55447, PgBouncer 56447; the brief's slot, not the 55436 and 3402 of `tasks.md`). No token, key, passphrase or certificate text is recorded here: tokens were written to files by the run-time issuer and read from them.

## Setup (9.1)

| Step | Command (abridged) | Result |
|---|---|---|
| Database | `scripts/with-docker-slot.sh scripts/compose.sh --profile pooler up -d --wait`, then `db-migrate.sh cloud-instance` twice | healthy; 8 changesets, second run "Previously run: 8" |
| Token issuer | `node dist/dev/issuer.js <dir>` (JWKS on 127.0.0.1:3401, key pair generated at run time, tokens in files of mode 0600) | 3 device tokens: tenant A, tenant B, tenant C |
| Seed | `npm run dev:seed -- <dir>` with the in-memory key wrap (`CLOUD_FAKE_KMS_MASTER_KEY`, random per run) | `k1: applied x4` (three `tenant-activated`, one `tenant-suspended` for C); `ack: installed (2 items)`; `provisioning: installed` |
| Dev server | the same Lambda handler behind `http.createServer` on `127.0.0.1:3402` | listening |

The seed imports a seeded certificate and CAF for tenant A as `EnvelopeItem` blobs through the in-memory `CloudProvisioningSource` and installs the lease 1 to 10,800 (type 39) through `CloudProvisioner`.

## Checks

| Task | Request | Status and answer |
|---|---|---|
| 9.2 | `GET /instance/v1/health` | 200, `instance.kind` `cloud`, `status` `ok` |
| 9.2 | `POST /fiscal/v1/sign`, no token | 401, port envelope, `UNAUTHENTICATED`, header `x-fiscal-port-version: 1.0.0` |
| 9.3 | sign, tenant A token, receipt body | 200 `signed`, number 1, `typeCode` 39, `instance.kind` `cloud`, `nonFiscal` false (real Chile signer, seeded 1,024-bit key) |
| 9.3 | the same sign again | 200 `replayed`, number 1 |
| 9.3 | `consult` of that key | `status` `signed`, number 1 |
| 9.3 | `folio-status` receipt | `used` 1 |
| 9.4 | `consult` of that key with the tenant B token | `status` `not_found` |
| 9.4 | sign with the tenant C token (suspended) | 403 `TENANT_SUSPENDED` |
| 9.5 | 20 signs in parallel (20 `curl` processes started together) | 20 answers `signed`, numbers 2 to 21, all distinct and consecutive; the database then held 21 documents, numbers 1 to 21, 21 distinct |
| extra | the production bundle `dist/src/handlers/api.js` (the file the scan checks, with the escaped PEM armour and CAF tag) called with an API Gateway event | 200 `signed`, number 22 |

## Defect found by this run and fixed

The first sign through the server answered `SIGNATURE_ERROR` after about ten seconds. Cause: the custody loader read `custody_item` rows inside the sign transaction while a Lambda environment has one database connection (OQ-M07-4), so the second connection waited until the connection timeout. The unit and database tests had pools of several connections and did not show it. Fix: `open()` reads the certificate and CAF rows before the transaction and the loader works on that snapshot; a regression test signs with a pool of one connection (`envelope-kms-custody.db.test.ts`). Recorded in `design.md` Build notes.

## Cleanup (9.6)

The dev server and the issuer were stopped by process id (no `pkill`); the tables of `mfl_cloud` were emptied (post-test state equals the baseline of step 8); the run directory with the master key and the tokens was removed; `db:destroy` result is in the step 8 report.
