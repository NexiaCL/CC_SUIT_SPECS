# Capability: sync-and-audit-reports

Routes 2, 3 and 6: the sync summary, the alert feed and the directory audit. Design D4. Data comes from the real PostgreSQL receiver of P12 (`sync_terminal`, `sync_gap`, `sync_item`, `sync_alert`) and from P05 (`pos_directory_audit`).

## ADDED Requirements

### Requirement: Sync summary per terminal
Route 2 SHALL return for each terminal of the scope `terminalId`, `storeId`, `highWaterMark`, `acceptedSales`, `openGapCount`, `openGapMissing` (sum of lengths of `OPEN` ranges) and `lastReceivedAt`, and `lagByDay` rows with `items`, `lagP50Seconds`, `lagP95Seconds` and `lagMaxSeconds` per UTC day of receipt. The lag SHALL be `received_at - created_at` and the answer SHALL carry the note `lagBasis` `terminal-clock`.

#### Scenario: Marks and gaps
- **WHEN** a terminal uploaded sequences 1 to 3 and 7 (gap 4 to 6 open)
- **THEN** the row SHALL show `highWaterMark` 7, `acceptedSales` 4, `openGapCount` 1 and `openGapMissing` 3

#### Scenario: Gap filled
- **WHEN** sequence 5 arrives afterwards
- **THEN** `openGapCount` SHALL be 2 and `openGapMissing` SHALL be 2

#### Scenario: Lag percentiles
- **WHEN** 5 items of a terminal on one day were received 10, 20, 30, 40 and 100 seconds after their `createdAt`
- **THEN** `lagP50Seconds` SHALL be 30, `lagP95Seconds` SHALL be 88 (continuous percentile: 40 + 0.8 x 60) and `lagMaxSeconds` SHALL be 100

#### Scenario: Scope and isolation
- **WHEN** `storeId` is given, and then a token of another tenant calls the same route
- **THEN** only terminals of that store SHALL be listed, and the other tenant SHALL get an empty list

#### Scenario: Offline terminal story
- **WHEN** a terminal sold offline for 4 hours and uploaded 120 sales at once
- **THEN** its `lagMaxSeconds` for that day SHALL be at least 14,400 and `items` SHALL be 120

#### Scenario: No bodies
- **WHEN** the answer is scanned for the body probe text `body-probe-31` of the stored items
- **THEN** it SHALL not be found

### Requirement: Alert feed
Route 3 SHALL return `sync_alert` rows of the tenant newest first with `alertId`, `storeId`, `terminalId`, `severity`, `code`, `keyString`, `details`, `raisedAt` and `notifiedAt`, with filters `severity` (`HIGH` or `MEDIUM`), `code` (one of the 7 alert codes), `storeId`, dates (by `raised_at`, optional here), `limit` 1 to 200 (default 50) and an opaque cursor.

#### Scenario: Filter by severity
- **WHEN** 3 HIGH and 4 MEDIUM alerts exist and `severity=HIGH` is requested
- **THEN** exactly 3 SHALL be returned, newest first

#### Scenario: Paging
- **WHEN** 120 alerts exist and the client follows `nextCursor` with `limit=50`
- **THEN** the pages SHALL hold 50, 50 and 20 with no repeated and no missing `alertId`

#### Scenario: Unknown code
- **WHEN** `code=BOGUS`
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED`

#### Scenario: Alert content has no secrets
- **WHEN** a row 3 alert exists for an item with the body probe text
- **THEN** the feed SHALL not contain the probe text, a body hash or a token

#### Scenario: Cross-tenant
- **WHEN** tenant B asks while tenant A has alerts
- **THEN** the list SHALL be empty

### Requirement: Directory audit
Route 6 SHALL return `pos_directory_audit` rows of the tenant in the date range newest first with `auditId`, `at`, `actorSub`, `action`, `targetId` and `detail`, paged as the alert feed. It SHALL show no PIN, verifier or token because none is stored.

#### Scenario: Rows after changes
- **WHEN** an operator is created and then deactivated through P05 and the route runs
- **THEN** it SHALL list `operator.created` and `operator.deactivated` newest first with the actor `sub`

#### Scenario: Range required
- **WHEN** `from` or `to` is missing
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED`

#### Scenario: Isolation
- **WHEN** another tenant calls the route
- **THEN** it SHALL see no row of the first tenant

### Requirement: Authentication of all report routes
Every route SHALL require a K2 user token with `aud` `cc-suite`, no `node_type`, and a role admitted by the allow-list `REPORT_ROLES` (default `*`: any role of the tenant; a comma list such as `tenant_admin,pos_report_viewer` restricts to those roles; a later change lets a tenant deselect roles in its console). A device token SHALL be 401, a user token whose roles are all outside a restricting list SHALL be 403 `FORBIDDEN`, and the tenant SHALL be the token's.

#### Scenario: Device token
- **WHEN** a terminal token calls route 2
- **THEN** the answer SHALL be 401 and no connection to the database SHALL be opened

#### Scenario: Any role by default
- **WHEN** `REPORT_ROLES` is `*` and a token with only `cashier_admin` calls routes 1 to 6
- **THEN** all SHALL be allowed (route 5 depends on the outbox permission, see `fiscal-reports`)

#### Scenario: Role outside a restricting list
- **WHEN** `REPORT_ROLES` is `tenant_admin,pos_report_viewer` and a token with roles `["cashier_admin"]` calls route 1
- **THEN** the answer SHALL be 403
