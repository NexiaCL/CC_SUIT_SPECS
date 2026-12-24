# Capability: sync-ingest-http-api

The HTTP adapter of the cloud receiver: neutral handlers shared with the branch server, the Lambda entry of `services/sync`, headers, errors, limits and packaging. Design D7 and D8. Caller authentication uses `verifyDeviceToken` of `cloud-kit`.

## ADDED Requirements

### Requirement: Order of checks
Every sync-v1 route handler SHALL check, in this order: authentication (401 `UNAUTHENTICATED`, one body for every failure), body size over 1,048,576 bytes (413 `BATCH_TOO_LARGE`, before parsing), `X-Sync-Api-Version` equal to `1` (426 `UNSUPPORTED_API_VERSION` with `supportedMajorVersions [1]`), JSON parse and closed-schema validation (400 `INVALID_REQUEST`), body `apiVersion` equal to the header (400 `INVALID_REQUEST`), `storeId` equal to the caller's store (403 `STORE_MISMATCH`), then the receiver. No error body SHALL echo a request value.

#### Scenario: Unauthenticated request is not parsed
- **WHEN** a request without `Authorization` carries a 2 MB body
- **THEN** the answer SHALL be 401 and the body SHALL not have been read (the test double of `rawBody` records 0 accesses)

#### Scenario: Oversize body
- **WHEN** an authenticated request has a body of 1,048,577 bytes
- **THEN** the answer SHALL be 413 `BATCH_TOO_LARGE` and no database connection SHALL be opened

#### Scenario: Version header missing or 2
- **WHEN** the header is absent, then `2`
- **THEN** both answers SHALL be 426 `UNSUPPORTED_API_VERSION` with `supportedMajorVersions` `[1]`

#### Scenario: Unknown member
- **WHEN** the body has a top-level member `extra`
- **THEN** the answer SHALL be 400 `INVALID_REQUEST` whose message does not contain `extra`

#### Scenario: Header and body versions differ
- **WHEN** the header is `1` and the body `apiVersion` is `"2"`
- **THEN** the answer SHALL be 400 `INVALID_REQUEST`

#### Scenario: Another store
- **WHEN** a terminal token of `STORE_1` uploads a batch with `storeId` `STORE_2`
- **THEN** the answer SHALL be 403 `STORE_MISMATCH` and `sync_item` SHALL hold 0 rows

### Requirement: Routes and response headers
`services/sync/serverless.yml` SHALL declare six `httpApi` events for the `api` function: `POST /sync/v1/uploads`, `POST /sync/v1/uploads/status`, `GET /sync/v1/terminals/{terminalId}/high-water-mark`, `POST /sync/v1/terminals/{terminalId}/gap-confirmations`, `ANY /sync/v1/suspended-sales` and `ANY /sync/v1/suspended-sales/{proxy+}`. Every response of the nine contract operations SHALL carry `X-Sync-Max-Api-Version: 1` and `Cache-Control: no-store`; the upload response SHALL also carry `X-Sync-Max-Batch-Items: 100` and `X-Sync-Max-Batch-Bytes: 1048576`. The recall routes SHALL answer 404 `NOT_SUPPORTED`. A method or path under the two `ANY` events that the contract does not define SHALL get the router's generic 404 `NOT_FOUND` (no `apiVersion` member, no `X-Sync-*` header).

#### Scenario: Event list
- **WHEN** a test parses `serverless.yml` after `serverless print` with the local params
- **THEN** it SHALL find exactly the 6 events above for function `api` (P05, P13 and P16 events are added by later changes of the lane and the test filters on the `/sync/v1` prefix)

#### Scenario: Headers on success and on error
- **WHEN** an upload succeeds and a second upload fails with 400
- **THEN** both responses SHALL carry the two headers `X-Sync-Max-Api-Version` and `Cache-Control`, and only the successful upload SHALL carry the two batch headers

#### Scenario: Recall route at the cloud
- **WHEN** `PUT /sync/v1/suspended-sales/{saleId}` and `GET /sync/v1/suspended-sales` are called with a valid token
- **THEN** both SHALL answer 404 `NOT_SUPPORTED`

### Requirement: Same handlers for the cloud and the branch server
The neutral handlers SHALL be exported from `@cc-suit/sync-store-pg` (the code lives in its `src/http` folder) as `createSyncHandlers({receiver, role, now})` returning one `NeutralHandler` per operation, with no import of `aws-lambda`, `express` or `pg`. The Lambda wrapper SHALL be the only code that depends on `aws-lambda`.

#### Scenario: Import boundary
- **WHEN** the lint test reads the import graph of `packages/sync-store-pg/src/http`
- **THEN** it SHALL find 0 imports of `aws-lambda`, `express` and `pg`

#### Scenario: Handlers run against the in-memory server
- **WHEN** the handlers are built over `createInMemorySyncServer({role:'BRANCH'})` and the 5 recall routes are called
- **THEN** they SHALL answer through the same status and header rules, which is the check that P15 can reuse them

### Requirement: CORS and packaging
CORS SHALL allow only the origins of the stage parameter (no wildcard outside the `local` stage), allow at least the headers `Authorization`, `Content-Type` and `X-Sync-Api-Version` (the file also allows `X-Correlation-Id`, `If-Match` and `If-None-Match` for the P05 routes), and expose at least `X-Sync-Max-Api-Version`, `X-Sync-Max-Batch-Items`, `X-Sync-Max-Batch-Bytes` and `Retry-After` through `exposedResponseHeaders` (the file also exposes `X-Correlation-Id` and `ETag`). The package SHALL contain only `dist/src/**` and production dependencies. `serverless package` SHALL succeed with no AWS credentials.

#### Scenario: Wildcard refused
- **WHEN** the stage parameter `corsOrigins` is `*` and the stage is `dev`
- **THEN** the config check SHALL fail

#### Scenario: Package content
- **WHEN** the zip listing of `serverless package` is read
- **THEN** it SHALL hold no `.ts` source, no `.env`, no test file, no `contracts/` of other services and no file outside `dist/src/**` and `node_modules`

### Requirement: Logs and metrics carry no bodies
Each request SHALL log one structured line with the route, status, tenant id, store id, node id, item count, accepted count, rejected count and duration, and SHALL NOT log a body, a `bodySha256`, a token or a header value.

#### Scenario: Log scan
- **WHEN** a batch whose items carry the text `body-probe-77` is uploaded with token `tok-probe-12` and the log is captured
- **THEN** the log SHALL contain neither string and SHALL contain the counts

### Requirement: Local development server
`services/sync/src/local/server.ts` SHALL serve the same handlers on `127.0.0.1:${POS_SYNC_PORT:-3300}` with `ADAPTERS=local`, refuse to start when the port is taken (message names `POS_SYNC_PORT`), and refuse to start with any `ADAPTERS` other than `local`.

#### Scenario: Port conflict
- **WHEN** port 3300 is bound before start
- **THEN** the server SHALL exit with a message naming `POS_SYNC_PORT` and no stack trace

#### Scenario: Bound to loopback
- **WHEN** the server runs
- **THEN** `lsof -i :3300` SHALL show the listener on `127.0.0.1` only

### Requirement: Performance placeholder
A batch of 100 items with bodies of about 4 KiB SHALL be processed in less than 1,500 ms on the reference development machine against the local database. The number is a labelled placeholder (the platform targets Q8 and OQ-16 are open); the test records the time and fails above the placeholder.

#### Scenario: Timing
- **WHEN** one request uploads 100 new items of about 4 KiB
- **THEN** the elapsed time SHALL be recorded in the report and SHALL be below 1,500 ms
