# Design: POS sync ingest service (P12)

Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.3, 6.5, 6.10 (L5), 8.1; `architecture.md` D-1 (`cloud-kit`, `sync-store-pg`, `services/sync`), D-5, R-3, R-12, notes 6, 7, 9; `parallel-plan.md` sections 3.1 (cloud services row), 6 (lane L5); the frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

E5 fixed the wire contract, the acceptance matrix and a suite that every receiver must pass. The in-memory server is the reference. This change writes the second implementation on PostgreSQL 16 (the engine of the cloud and of the branch server, D-5), behind the same method names, and wraps it in the HTTP adapter, token verification and Serverless packaging. Tenancy follows the Phase 1 pattern: the tenant comes from the verified token, every table has forced row-level security, and every transaction sets `app.tenant_id` through `withTenant`.

## Goals / Non-goals

Goals: a receiver that passes the suite in role `CLOUD`; the same handlers reusable by the branch server (round 7); no business logic duplicated between cloud and branch; tenancy proved by the harness; durability before acknowledgement proved by a failing commit test.
Non-goals: the client, the relay, K5 (P13 plugs into a hook defined here), the operator directory, reporting views, real AWS adapters, SNS or SQS.

## D1. Package map

| Package or folder | Content | Imports |
|---|---|---|
| `packages/cloud-kit/src/http` | `ApiRequest`, `ApiResponse`, `NeutralHandler`, `createRouter`, `json`, `ApiError`, CORS and correlation id helpers | no `pg`, no `aws-lambda`, no `node:*` except `node:crypto` for ids |
| `packages/cloud-kit/src/db` | `TenantPool`, `withTenant`, `isTenantId`, `createPool` | `pg` |
| `packages/cloud-kit/src/auth` | `KeySet`, `createJwksKeySet`, `createK2Verifier` with `verifyUserToken` and `verifyDeviceToken`, `requireTenantAdmin`, `requireDevice` | `node:crypto` |
| `packages/cloud-kit/src/lambda` | `createApiHandler` (memoised runtime, 500 without cause) | `aws-lambda` types only |
| `packages/cloud-kit/src/config` | typed config loader with secrets redacted in errors | none |
| `packages/cloud-kit/test-support` | `signTestToken`, `createTestKeySet`, `fakeClock` (not in the published entry) | |
| `packages/sync-store-pg/src` | `createPgSyncReceiver(deps)` (the 9 methods; `role`, `ackLevelReader` and `recall` ports; the 5 recall methods answer 404 `NOT_SUPPORTED` by default), `ranges.ts` (gap range arithmetic), `alerts.ts`, `body-validator.ts` (`createBodyValidator`, D4b), `hooks.ts`, `http/sync-handlers.ts` | `pg` types, `@cc-suit/sync-core` contract, `@cc-suit/cloud-kit/http` |
| `packages/sync-store-pg/conformance` | `pg-sync-factory.ts` for `runSyncConformance` | test only |
| `services/sync/src` | `handlers/api.ts` (Lambda entry), `http/routes.ts`, `config/`, `core/compose.ts`, `local/server.ts` (dev server) | |

D2 (answers OQ-E3-4): `NeutralHandler` and its request and response types live in `packages/cloud-kit/src/http/neutral.ts`. The branch server of E3 holds a local copy with the same shape; P15 replaces it with an import of `@cc-suit/cloud-kit/http`. The `http` entry has no `pg` import, so the image rule of E3 ("no `pg` outside `src/db/`") is not touched.

## D3. K2 verification modes

`createK2Verifier({keySet, issuer, clock, audience: 'cc-suite'})`:
- `verifyUserToken(token)`: RS256, `typ` `JWT`, `iss` equal to the configured issuer, `aud` `cc-suite`, `nbf` with a skew of 60 s (E1 D9 entry 4 is refused at 100 s before `nbf`, "beyond the 60 s skew") and `exp` with no skew, `tenant_id` present, **no `node_type`** (E1 D8). Returns `{tenantId, sub, roles}`.
- `verifyDeviceToken(token)`: same signature rules, `node_type` present and one of `terminal`, `branch_server`, `roles` equal to `["terminal"]` or `["branch-relay"]` matching the node type, `tenant_id`, `store_id`, `generation` and `cnf.jkt` present, `store_id` equal to the store scope id, `sub` equal to the terminal scope id for a terminal. Option `expGraceSeconds` (0 to 604,800, default 0) widens `exp` for LAN servers (E1 D13, used by P15). Returns `CallerContext` (E5 D3: `tenantId`, `storeId`, `nodeType`, `nodeId = sub`), `generation` and `cnf.jkt`.
- The 12 golden tokens of E1 D9 are run against both modes; the table of E1 gives the expected result (entries 1 and 2 accepted by the device mode and refused by the user mode; entries 3 to 12 refused by both).
- JWKS: `createJwksKeySet({url, fetch, clock})` accepts `https:` only; `http:` is accepted only when `ADAPTERS=local` and the host is `127.0.0.1` or `localhost` (finding F-5); timeout 3,000 ms; response size cap 65,536 bytes; RSA modulus at least 2,048 bits; at most one refetch per 30 s on an unknown `kid`; the last good set is kept when a refetch fails; a set that fails to parse never replaces the good one. An optional `KeySetStore` port persists the last good set (the branch server of P15 stores it in its database so a restart without a cloud link still verifies). Cache lifetime follows `Cache-Control: max-age` between 60 and 300 s (default 300).
Revocation: a device token is accepted until its `exp` (E1 D7 bound: 600 s plus request time with defaults). The cloud does not read `pos_device_revocation` (P05) in this change; that list serves the LAN.

## D4. Tables (changelog folder `core/`, files `0001` to `0199`; tenant template with forced RLS; registered in the isolation harness)

| Table | Columns (all `NOT NULL` unless stated) | Keys and indexes |
|---|---|---|
| `sync_terminal` | `tenant_id`, `terminal_id` uuid, `store_id` uuid, `high_water_mark` bigint >= 0, `accepted_sales` bigint >= 0, `first_seen_at` timestamptz | pk `(tenant_id, terminal_id)` |
| `sync_item` | `tenant_id`, `kind` text (4 values), `terminal_id` uuid, `sequence` bigint >= 1, `item_uuid` uuid, `store_id` uuid, `batch_id` uuid, `body_sha256` char(64), `body_text` text, `body` jsonb generated from `body_text`, `created_at` timestamptz (terminal clock), `received_at` timestamptz | pk `(tenant_id, kind, terminal_id, sequence)`; unique `(tenant_id, item_uuid)`; index `(tenant_id, store_id, received_at)` |
| `sync_gap` | `tenant_id`, `terminal_id`, `from_seq` bigint, `to_seq` bigint >= `from_seq`, `state` text (`OPEN`, `PENDING`, `CLOSED`, `LOST`), `updated_at` | pk `(tenant_id, terminal_id, from_seq)`; check no overlap is enforced by the range code and by a test that scans for overlaps after every random operation |
| `sync_alert` | `tenant_id`, `alert_id` uuid, `store_id`, `terminal_id`, `severity`, `code`, `key_string` null, `dedup_key` text, `details` jsonb, `raised_at`, `notified_at` null | pk `(tenant_id, alert_id)`; unique `(tenant_id, code, dedup_key)` |

`body_text` is the canonical JSON text of the item body as received (and equal, after `canonicalJson`, to what hashed to `body_sha256`); the generated `body` column serves reporting (P20) without a second write (OQ-P12-5). `sync_item` rows are never updated or deleted by the application role (grants are `SELECT, INSERT`); a trigger refuses UPDATE and DELETE. `sync_terminal` and `sync_gap` are updated by the receiver only.
The rows of the E5 matrix map to SQL as follows, evaluated per item in the order of E5 D9 inside the batch transaction:

| Step | SQL meaning |
|---|---|
| Precondition 1 and 2 | In code, before any query: size of `canonicalJson(body)` at most 262,144 bytes, `sha256` equals `bodySha256` |
| Precondition 3 | Terminal caller: `key.terminalId = nodeId` in code. Binding: `INSERT INTO sync_terminal ... ON CONFLICT DO NOTHING`, then read `store_id`; different from the batch `storeId` gives `TERMINAL_STORE_MISMATCH` and the HIGH alert |
| Rows 2, 3 | `SELECT item_uuid, body_sha256 FROM sync_item WHERE tenant_id = $1 AND kind = $2 AND terminal_id = $3 AND sequence = $4`; found with the same uuid and hash is `ALREADY_KNOWN`; same uuid and another hash is `KEY_REUSED_DIFFERENT_PAYLOAD`; another uuid is `UUID_MISMATCH` |
| Row 4 | `SELECT 1 FROM sync_item WHERE tenant_id = $1 AND item_uuid = $2` with another key is `UUID_REUSED_DIFFERENT_KEY` (row 3 wins when both apply and the alert carries `alsoUuidReused: 1`) |
| Validator | `bodyValidator(kind, key, body)`; failure is `VALIDATION_FAILED`, or `BODY_KIND_INVALID` for a `SALE` item whose body `kind` fails D4b |
| Rows 1 and 5 | `INSERT INTO sync_item ...`; for `SALE`, mark and gaps as in D5 |

A key found in the table by another transaction that committed after the first `SELECT` is handled by `INSERT ... ON CONFLICT DO NOTHING RETURNING`: no row returned means the item is re-read and evaluated again (at most 2 passes), so the answer is `ALREADY_KNOWN`, never a 500.

## D4b. The sale body validator (amendment A-12)

E5 leaves the validator pluggable and its in-memory default accepts every body; the real validator is built here as `createBodyValidator()` in `packages/sync-store-pg/src/body-validator.ts` and is the default of `createPgSyncReceiver` and of `services/sync` (`core/compose.ts`). For an item of kind `SALE` it checks, in this order: (1) the body root member `kind` is the string `SALE` or `RETURN` (the values of `SALE_BODY_KINDS`, case sensitive); a missing member, another value or a non-string gives `REJECTED` with `code` `BODY_KIND_INVALID`, `ackLevel` `NOT_ACKNOWLEDGED`, nothing stored and no alert (a rejection code of the existing answer, no wire change); (2) the identity members of the default rule (OQ-P12-1): `saleId`, `terminalId` or `sequence`, when present, equal the key parts, else `VALIDATION_FAILED`. For the other three kinds only step 2 applies and `kind` is not read (a `TILL_EVENT` body may carry any `kind`). A `RETURN` takes the next terminal sequence like a sale, so the mark, the gap rules and the key string are the same for both and the receiver does not branch on `kind` anywhere else. The validator runs after rows 2 to 4 (E5 D9), so a replay of a stored item stays `ALREADY_KNOWN` even if a later release tightens the validator. The `kind` is stored in `body_text` only; P20 reads it from the generated `body` column. The conformance factory passes the options of `createInMemorySyncServer` through (including `bodyValidator`), so the suite runs with the permissive validator for its generic bodies and with `saleKindValidator` for the A-12 scenarios, and a separate test file runs the same A-12 scenarios against `createBodyValidator()`, so the real validator and the conformance fixture agree.

## D5. Concurrency, mark and gaps

Before evaluating a batch the receiver takes `pg_advisory_xact_lock(hashtextextended(tenant_id || ':' || terminal_id, 0))` for each distinct terminal of the batch, in ascending order of the terminal id (so two batches cannot deadlock). Two parallel uploads of the same 50 keys serialise on the lock and produce 50 `ACCEPTED` and 50 `ALREADY_KNOWN` in total (the E5 chaos expectation). Different terminals do not wait for each other.
For a `SALE` accepted for the first time with sequence `s` and mark `m`: `s = m + 1` raises the mark; `s > m + 1` raises the mark to `s` and inserts the gap range `(m+1, s-1)` in state `OPEN` (one row for a jump of any size); `s <= m` and `s` inside a gap range of state `OPEN` or `PENDING` splits or shrinks the range (`ranges.ts`, pure, no SQL) and the number is filled; `s <= m` inside a `CLOSED` or `LOST` range, or inside no range and not accepted, gives `ACCEPTED` and the alert `GAP_CONTRADICTION`. The range code is tested against a naive per-number model with 1,000 random operations (seeded) and after each one the ranges must be sorted, non-overlapping and adjacent ranges of equal state merged.
`getHighWaterMark` reads the row and the first 20 `OPEN` ranges; `localLastSequence` below the mark raises `COUNTER_ROLLBACK`. `confirmGaps` applies the table of E5 D8 and raises `LOST_SEQUENCE` for `LOST`.

## D6. Durability and alerts

The batch runs in one `withTenant` transaction. The response is built after `COMMIT` returns. If `COMMIT` or any statement fails the whole request answers 503 `UNAVAILABLE` (E5 D10) and no row of the batch is visible. Alerts are rows of `sync_alert` written in the same transaction (the durable `AlertSink`); the row is created once per `(tenant, code, dedup_key)` by `INSERT ... ON CONFLICT DO NOTHING`. After commit a `AlertNotifier` port is called (default adapter: one structured log line with code, severity, tenant, store, terminal and key string, no body); a failing notifier leaves `notified_at` null and `hooks.flushAlerts()` and a scheduled call retry it until it succeeds once (E5 scenario "Sink failure does not lose the rejection"; OQ-P12-2).
`hooks` for the suite: `failNextCommit` makes the next `COMMIT` fail by a test wrapper of the pool client; `restart` builds a new pool and receiver over the same database; `storedCount(kind)` is `SELECT count(*) FROM sync_item WHERE tenant_id AND kind`; `storedWriteCount` counts `INSERT` statements through the wrapper; `setNow` replaces the clock port; `alerts()` reads `sync_alert` for the tenant.

## D7. HTTP adapter (`http/sync-handlers.ts`, shared with the branch server)

Order of checks for every route: (1) authenticate (cloud-kit device mode; failure 401 `UNAUTHENTICATED` with one body), (2) body size over 1,048,576 bytes gives 413 `BATCH_TOO_LARGE` before parsing, (3) `X-Sync-Api-Version` absent or not `1` gives 426 `UNSUPPORTED_API_VERSION` with `supportedMajorVersions [1]`, (4) JSON parse and closed-schema validation with the E5 schemas (400 `INVALID_REQUEST`, no echo), (5) body `apiVersion` equal to the header, (6) `storeId` equal to the caller's store (403 `STORE_MISMATCH`), (7) call the receiver. Responses carry `X-Sync-Max-Api-Version: 1`, `Cache-Control: no-store`, and for the upload route `X-Sync-Max-Batch-Items` and `X-Sync-Max-Batch-Bytes`. Routes 5 to 9 answer 404 `NOT_SUPPORTED` in role `CLOUD`. Request values are never echoed in an error message. Throttling (429 `THROTTLED`) is the API Gateway's and never reaches the Lambda: the service emits no `Retry-After` header and no `retryAfterSeconds` (the error body keeps the optional member of the frozen schema). No sync-v1 route answers 409: a replay is a 200 `ALREADY_KNOWN`.
A terminal caller cannot reach another terminal's status or mark (404 is not used: E5 gives `TERMINAL_NOT_IN_SCOPE` for items and 403 `FORBIDDEN` for the read routes).

## D8. Serverless

`services/sync/serverless.yml`: `frameworkVersion: '3'`, `provider.runtime: nodejs22.x`, one function `api` (`handler: dist/src/handlers/api.handler`, `timeout: 15`, `memorySize: 512`) with six `httpApi` events: `POST /sync/v1/uploads`, `POST /sync/v1/uploads/status`, `GET /sync/v1/terminals/{terminalId}/high-water-mark`, `POST /sync/v1/terminals/{terminalId}/gap-confirmations`, `ANY /sync/v1/suspended-sales`, `ANY /sync/v1/suspended-sales/{proxy+}` (the last two only to answer `NOT_SUPPORTED` for the five recall operations of the contract; any other method or path under them reaches the Lambda and gets the router's generic 404 `NOT_FOUND`, see B-10). P05, P13 add their functions to the same file later in the lane. Phase 1 lessons applied: per-stage params files `params/<stage>.yml` of the service (`local`, `dev`, and `release` added by `pos-sync-service-aws-deploy`; Serverless 3.40.0 resolves `${ssm:}` in every loaded params file), `package.patterns` allow-list `dist/src/**` and nothing else, CORS with `exposedResponseHeaders` (`X-Sync-Max-Api-Version`, `X-Sync-Max-Batch-Items`, `X-Sync-Max-Batch-Bytes`, `Retry-After`, plus `X-Correlation-Id` and `ETag` for the P05 routes) and `allowedHeaders` (`Authorization`, `Content-Type`, `X-Sync-Api-Version`, plus `X-Correlation-Id`, `If-Match` and `If-None-Match` for the P05 routes), origins from a parameter, no wildcard in a non-local stage. `serverless package` runs without credentials. Local dev server `the `dev` script of the `services/sync` workspace` on `POS_SYNC_PORT` 3300 bound to `127.0.0.1`, started by the same compose function. Config values and secrets (`DB_*`, `K2_JWKS_URL`, `K2_ISSUER`, `ADAPTERS`) come from env or SSM, never from source; the config loader errors name the variable and never print a value.

## D9. Findings: needed but not in a frozen input

Resolved by S-1 amendment A-20: the former F-6 (K2 fixtures). Tests read `vendor/k2/` (copied from ADMIN `contracts/k2` by the orchestrator at the end of wave 0, gate W0; lanes never create it). If the folder still holds only `PENDING` at build time the builder stops and reports; no golden test is marked `todo`. `signTestToken` covers claims the fixtures do not hold. Resolved by A-22 d: `jose` is installed in `services/sync` by E3; this change does not need it (the verifier uses `node:crypto`). The numbers F-1 to F-5 and F-7 are kept.

| # | Finding | Resolution |
|---|---|---|
| F-1 | E5 gives the receiver methods and the conformance suite but no HTTP adapter, and round 7 wants the branch server to reuse the cloud handlers. No lane owns a shared place. | The neutral handlers live in `packages/sync-store-pg/src/http` (owned here, L5) and take the receiver as a port, so P15 imports them. |
| F-2 | The body of a `SALE` item is opaque in E5 except the root `kind` (A-12) and the shape of the sale body is P01's (group A, written in parallel). The validator and P13 and P20 depend on it. | Validator D4b (OQ-P12-1): `kind` is `SALE` or `RETURN`; when the body root has `saleId`, `terminalId` or `sequence`, each must equal the key part; other absent members are accepted. P13 states the paths it reads and P01 must satisfy them (`contracts/k5/sale-body-expectation.json`). |
| F-3 | P20 needs a read-only database role on `pos_sync`; `docker/initdb/01-roles.sql` (E3, root) creates only the three application roles. | No change here. P20 uses `pos_sync_app` through `default_transaction_read_only=on` and `security_invoker` views (stated in P20). A dedicated role is an E3 spec update. |
| F-4 | The branch server needs the same ingest DDL (`pos_branch`) and owns only `services/branch-server/**`. | The four ingest changesets carry the header comment `-- shared: sync-store-pg` and no cloud-only object; P15 copies them and a parity test compares the copies (D10). |
| F-5 | JWKS must be https only, but the local stage and the e2e run on loopback. | Loopback `http:` accepted only with `ADAPTERS=local`; a test refuses it with `ADAPTERS=dev`. |
| F-7 | P15 (branch server, wave 3) needs the receiver in role `BRANCH`, an ack level reader, a recall port, the `expGraceSeconds` option and the key set store, and cannot edit this package. | Extension points are part of this change (capability `sync-store-pg`, requirement "Receiver and verifier extension points"; capability `cloud-kit-tenancy-auth`). |

## D10. Shared DDL with the branch server

The four tables of D4 are written in four files `0001-sync-terminal.sql` to `0004-sync-alert.sql` with the header comment `-- shared: sync-store-pg`. They use no function or extension beyond `gen_random_uuid()`. The files carry the literal cloud role name `pos_sync_app` in their policies and grants. The branch copy (P15) replaces `pos_sync_app` by `pos_branch_app`, and P15's parity test applies the same replacement to the cloud files and compares the result byte for byte. A change of these files after merge is a spec update of both changes.

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P12-1 | Sale body validation | Root `kind` is `SALE` or `RETURN` (A-12, `BODY_KIND_INVALID`), identity members agree with the key when present (F-2). A schema check replaces the identity part after P01 |
| OQ-P12-2 | Where alerts go | Durable table plus structured log; no SNS adapter in Phase 2 |
| OQ-P12-3 | An alert row of a rejected item when the batch commit fails | Rolled back with the batch; the client retries and the alert is raised again |
| OQ-P12-4 | Provenance of the `cloud-kit` copy | `packages/cloud-kit/PROVENANCE.md` with the source repo, commit and a sha256 per copied file; not a drift gate |
| OQ-P12-5 | Body storage | `body_text` plus generated `body jsonb` |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| PostgreSQL differs from the in-memory server under concurrency | Double row or deadlock | Advisory lock per terminal, `ON CONFLICT`, parallel upload test, suite chaos run on PostgreSQL |
| Lock contention of one busy terminal | Slower batches for that terminal | One terminal uploads in sequence anyway; the lock is held for one batch (at most 100 items) |
| Gap range bug after a restore | Wrong alerts | Range code is pure and property tested |
| `cloud-kit` copy diverges from TENANT_ADMIN | Security fix missed | Provenance file, header comments, follow-up proposal (R-12) |
| Lambda cold start with the JWKS fetch | First call slow | Key set cached per runtime; a failed first fetch answers 503 `UNAVAILABLE` and is retried |

## Differences found by the build (closing session of 2026-12-23)

Found while closing the change (sections 6.4, 7 to 12); none touches a frozen contract (`contracts/sync-v1`, `vendor/k2`). The artifacts above were edited first.

| # | Difference | Resolution |
|---|---|---|
| B-1 | D8 named the params files `serverless/params.{local,dev}.yml`; they are `services/sync/params/<stage>.yml`, and the deploy change added the stage `release` | D8 text updated |
| B-2 | CORS lists: the file allows six headers and exposes six (the P05 routes need `If-Match`, `If-None-Match`, `ETag`, `X-Correlation-Id`) | D8 text and the requirement "CORS and packaging" updated |
| B-3 | The handlers are exported from the package root `@cc-suit/sync-store-pg` (the sub-path alias `@cc-suit/sync-store-pg/http` is not in `tsconfig.paths.json`, a file the lane does not own) | the requirement "Same handlers for the cloud and the branch server" updated; P15 imports from the root |
| B-4 | D7 said the handler maps a `Retry-After` it receives; the service never receives one (API Gateway answers 429 itself) and emits none | D7 text updated; `Retry-After` is exposed by CORS only |
| B-5 | `serverless.yml` now holds more than six events and a second function (P05 and P13 added theirs); the event-list scenario already filters on the `/sync/v1` prefix | none needed |
| B-6 | `tables.isolation.test.ts` asserted an empty coverage audit of the whole database; once P05 and P13 put their tables in `pos_sync` the audit reported 8 unregistered tables (the seven operator tables and `k5_outbox`) | the test audits only the four sync tables (the others are audited by `operators/tables.isolation.test.ts`) |
| B-7 | The mutation spot check (task 7.3) found two rules no test pinned: the store check of the handler before the receiver, and `ON CONFLICT DO NOTHING` of the item insert (the advisory lock hides it) | two tests added: `sync-handlers.test.ts` (receiver not called) and `statements.db.test.ts` |
| B-8 | The provenance test compared unadapted copies with the working tree of the sibling; the sibling moved its sources to `backend/` | the test reads the source with `git show <commit>:<path>` |
| B-9 | Task 5.7 names `runLayerProof('L5', 'CLOUD', factory)`; the function takes `('L5', factory, {role, layer})` | task text only |
| B-10 | `ANY /sync/v1/suspended-sales/{proxy+}` sends every method and path to the Lambda. The five recall operations answer 404 `NOT_SUPPORTED` with the sync headers, but a method or path the contract does not define (`DELETE /sync/v1/suspended-sales/{id}` in the curl run, line r4) gets the router's generic 404 `NOT_FOUND`, a body without `apiVersion` and no `X-Sync-Max-Api-Version` or `Cache-Control` header; the sentence "every response carries the two headers" was too wide | no code change (the answer is a 404 either way and ships nothing to QA): D8 and the requirement "Routes and response headers" now say that the headers are carried by every response of the nine contract operations and that anything else under the `ANY` events gets the router's generic 404 |
