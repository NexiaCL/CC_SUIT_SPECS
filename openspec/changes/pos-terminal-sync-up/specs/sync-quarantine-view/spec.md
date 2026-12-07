# Capability: sync-quarantine-view

The supervisor view of quarantined upload entries, the reason texts, and the export text for support. Route `sync-status/quarantine`. `apps/terminal/src/app/features/sync-status/quarantine-view.component.ts` and `packages/sync-core/src/client/quarantine.ts`. Design D12. What the view offers is stated from E5 D5 (every rejection is permanent, no route re-opens a key) and E4 (no operation leaves `QUARANTINED`).

## ADDED Requirements

### Requirement: The reader lists quarantined entries without bodies
`quarantine.list()` SHALL return the oldest 200 entries of `list('QUARANTINED', {limit: 200})` (ascending `enqueuedAt`, ties by `entryId`) as rows `{entryId, kind, key, origin, code, reason, enqueuedAt, attempts, ackLevel, bodySha256}`, with `origin` and `code` from `parseQuarantineReason`, `bodySha256 = sha256(canonicalJson(body))`, and the total from `counts().quarantined`. A row SHALL NOT contain the body or any part of it. A reason string that does not parse SHALL give origin `LOCAL` and code `UNKNOWN`.

#### Scenario: Rows
- **WHEN** 3 entries are quarantined with `BRANCH:UUID_MISMATCH`, `CLOUD:VALIDATION_FAILED` and `LOCAL:ITEM_TOO_LARGE`
- **THEN** the rows SHALL be in `enqueuedAt` order with origin and code `BRANCH`/`UUID_MISMATCH`, `CLOUD`/`VALIDATION_FAILED`, `LOCAL`/`ITEM_TOO_LARGE`, each with its key string and `ackLevel`

#### Scenario: No body
- **WHEN** a quarantined body contains `CANARY-7731`
- **THEN** the serialised rows SHALL not contain it

#### Scenario: More than 200
- **WHEN** 230 entries are quarantined
- **THEN** the list SHALL hold 200 rows, the total SHALL be 230, and the view SHALL show `sync.quarantine.showing` with 200 and 230

#### Scenario: Unknown reason format
- **WHEN** an entry has the reason `SOMETHING`
- **THEN** its row SHALL have origin `LOCAL`, code `UNKNOWN`, and the view SHALL show `sync.quarantine.reason.UNKNOWN`

#### Scenario: Read only
- **WHEN** the reader is built over a store that records write calls and `list()` and `exportEntryText()` run
- **THEN** the store SHALL receive 0 write calls

### Requirement: Only a permitted operator sees the list
The view SHALL read nothing and show `sync.quarantine.denied` unless `evaluatePermission(policy, roles, {permission: 'report.sync', ...})` of P01 answers `ALLOW` for the current operator; no operator, `DENY` and `REQUIRES_APPROVAL` SHALL all show the denied text (OQ-P14-9). The view SHALL NOT start an approval dialog.

#### Scenario: Supervisor
- **WHEN** the operator has the default role `supervisor`
- **THEN** the list SHALL load

#### Scenario: Cashier
- **WHEN** the operator has the default role `cashier`
- **THEN** the denied text SHALL show and `quarantine.list()` SHALL not have been called

#### Scenario: No operator context
- **WHEN** `OperatorContext` is not provided (the fail-closed default `NO_OPERATOR_CONTEXT`)
- **THEN** the denied text SHALL show

#### Scenario: Operator changes while open
- **WHEN** the operator signs out while the list is shown
- **THEN** the list SHALL be cleared and the denied text SHALL show

### Requirement: Reasons in plain words, origin in words
Each row SHALL show the kind text (`sync.quarantine.kind.<KIND>`), the key string, the origin text (`sync.quarantine.origin.<ORIGIN>`: branch server, cloud, this terminal), the reason text (`sync.quarantine.reason.<CODE>`), the time since `enqueuedAt`, `attempts` and the level. Texts SHALL exist for the 10 distinct codes and the fallback `UNKNOWN`, in es-CL and en.

#### Scenario: Every code has a text
- **WHEN** the 9 codes of `REJECT_CODES` and `BODY_INVALID` are rendered in both languages
- **THEN** each SHALL show a non-empty text that differs from the raw code

#### Scenario: Restored terminal wording
- **WHEN** the reason is `CLOUD:UUID_MISMATCH` in English
- **THEN** the text SHALL say that the sale number was already received with a different sale id and that this can mean a restored or copied terminal

### Requirement: No editing, no deleting, no re-sending
The view SHALL offer no control that edits, deletes, resolves, re-queues or re-sends an entry, because E5 makes every rejection permanent and E4 has no operation that leaves `QUARANTINED`. It SHALL show the fixed sentence `sync.quarantine.noEdit` (a rejected record cannot be edited or sent again here; export it for support). The client and the view SHALL call no `UploadQueueRepository` write method on a quarantined entry. If a later change adds a re-queue operation to E4 and E5, a retry control SHALL be added by a spec update to this change.

#### Scenario: No action controls
- **WHEN** the component is rendered with 3 rows
- **THEN** the only buttons SHALL be reload, open detail, export, copy and close; there SHALL be no button whose label contains retry, resend, delete, resolve or edit in either language

#### Scenario: The sentence
- **WHEN** the list is shown
- **THEN** `sync.quarantine.noEdit` SHALL be visible above the list

#### Scenario: No write calls
- **WHEN** a user opens and closes every detail, exports and copies
- **THEN** the store SHALL receive 0 write calls

#### Scenario: Entry stays quarantined
- **WHEN** a cycle, a restart and a purge run after the view was used
- **THEN** the entry SHALL still be `QUARANTINED` and `counts().quarantined` SHALL be unchanged

### Requirement: Export entry text for support
`exportEntryText(row, exportedAt)` SHALL return exactly these lines in this order, separated by line feeds and ending without a trailing blank line: `CC Suit sync quarantine export v1`, `key: <key string>`, `kind: <kind>`, `reason: <origin>:<code>`, `enqueuedAt: <iso>`, `attempts: <n>`, `ackLevel: <0|1|2>`, `bodySha256: <64 hex>`, `entryId: <uuid>`, `exportedAt: <iso>`. It SHALL contain no body, tender, operator or customer data. The detail panel SHALL show the text in a read-only, selectable block with a "copy" button; a clipboard failure SHALL show `sync.quarantine.copyFailed` and leave the text selectable.

#### Scenario: Golden text
- **WHEN** the row is `SALE:<T1>:42:<U42>`, reason `CLOUD:UUID_MISMATCH`, enqueued `2026-12-04T10:00:00.000Z`, attempts 3, level 0, hash `aaaa...` (64 characters) and the export time is `2026-12-04T11:00:00.000Z`
- **THEN** the text SHALL be the 10 lines in the order above with those values

#### Scenario: No body in the export
- **WHEN** the body contains `CANARY-7731`
- **THEN** the text SHALL not contain it, nor the substring `body:` , `amount` or `tender`

#### Scenario: Copy
- **WHEN** the copy button is pressed and the clipboard resolves
- **THEN** the clipboard SHALL receive the text and `sync.quarantine.copied` SHALL be announced in a polite live region

#### Scenario: Copy fails
- **WHEN** the clipboard rejects
- **THEN** `sync.quarantine.copyFailed` SHALL show and the text block SHALL remain selectable

### Requirement: Keyboard first, loading and errors visible
The list SHALL be a table with one focusable row at a time; the Up and Down keys SHALL move the row, Enter SHALL open the detail of the row, Escape SHALL close it and return focus to the row, and `R` SHALL reload. A load SHALL show `sync.quarantine.loading` and disable the reload control; a failed load SHALL show `sync.quarantine.loadError` and an enabled reload control. An empty list SHALL show `sync.quarantine.empty`. Focus SHALL be trapped inside the open detail.

#### Scenario: Keyboard walk
- **WHEN** 3 rows are shown and the user presses Down, Down, Enter, Escape
- **THEN** the detail of row 3 SHALL open and close and focus SHALL return to row 3

#### Scenario: Loading
- **WHEN** the fake reader has not resolved
- **THEN** `sync.quarantine.loading` SHALL show and the reload control SHALL be disabled

#### Scenario: Load error
- **WHEN** the reader rejects
- **THEN** `sync.quarantine.loadError` SHALL show, the reload control SHALL be enabled, and pressing it SHALL call the reader again

#### Scenario: Empty
- **WHEN** no entry is quarantined
- **THEN** `sync.quarantine.empty` SHALL show

#### Scenario: Accessibility
- **WHEN** axe runs over the list and the detail in both languages
- **THEN** it SHALL report 0 violations and the table SHALL have a caption and column headers
