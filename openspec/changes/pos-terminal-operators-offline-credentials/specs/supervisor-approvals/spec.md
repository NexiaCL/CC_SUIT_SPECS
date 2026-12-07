# Capability: supervisor-approvals

`pos-core/src/operators/broker.ts` and `features/operator-login/approval-dialog.component.ts`. Design D7. Acceptance criterion 7.

## ADDED Requirements

### Requirement: Grant checks, in order
`grant(request, approverId, supervisorPin)` SHALL check in this order: the snapshot is not `NONE` or `EXPIRED` (`SNAPSHOT_EXPIRED`); the approver is in the snapshot, active and not revoked (`APPROVER_NOT_ALLOWED`); the approver differs from the requester (`APPROVAL_SELF`); the approver has a supervisor verifier (`APPROVER_NO_SUPERVISOR_PIN`); no lock on `<approverId>#sup` (`LOCKED`); the supervisor PIN verifies; `evaluatePermission` for the approver's roles returns `ALLOW` for the request (`APPROVER_LIMIT` otherwise); and the approver holds `approval.grant`.

#### Scenario: Supervisor approves a 10 percent discount
- **WHEN** a cashier requests `sale.discount.apply` with percent `"10"` and a supervisor with the right PIN is chosen (role limit 20)
- **THEN** the result SHALL be an `Approval` with `permission` `sale.discount.apply`, the approver id, a fresh `approvalId` and `limitSnapshot.percent` `"10"`

#### Scenario: Approver limit too low
- **WHEN** the request is a 25 percent discount and the supervisor's limit is 20
- **THEN** the result SHALL be `APPROVER_LIMIT` and no event for a granted approval SHALL be written

#### Scenario: Self approval
- **WHEN** the approver is the requester
- **THEN** the result SHALL be `APPROVAL_SELF` before any PIN is hashed

#### Scenario: Approver revoked at the last sync
- **WHEN** the approver's id is in `revokedOperatorIds`
- **THEN** the result SHALL be `APPROVER_NOT_ALLOWED`

#### Scenario: Wrong supervisor PIN
- **WHEN** the supervisor PIN is wrong 5 times
- **THEN** the 6th attempt SHALL be `LOCKED` and the login PIN of the same operator SHALL still work

#### Scenario: Cashier chosen as approver
- **WHEN** the chosen approver has the cashier role only
- **THEN** the result SHALL be `APPROVER_NOT_ALLOWED` or `APPROVER_LIMIT` without revealing which

### Requirement: Snapshot expiry bounds offline approvals
After the snapshot expires, `grant` SHALL fail with `SNAPSHOT_EXPIRED` whatever the approver; an expired lease with an unexpired snapshot SHALL not stop `grant` for an open sale.

#### Scenario: Expired snapshot
- **WHEN** the clock passes `expiresAt` and a valid supervisor PIN is given
- **THEN** the result SHALL be `SNAPSHOT_EXPIRED`

#### Scenario: Revoked user offline after the bound
- **WHEN** an approver was revoked in the cloud, the terminal never synced, and the snapshot expires 72 hours after it was issued
- **THEN** approvals SHALL succeed before the expiry (the documented exposure) and fail after it

#### Scenario: Lease expired, snapshot valid
- **WHEN** the device lease is `EXPIRED` and the snapshot `VALID`, inside an open sale
- **THEN** `grant` SHALL succeed, and the test name SHALL state that the lease controls the start of a sale and the snapshot controls approvals

### Requirement: Validity, single use and match
An approval SHALL be valid 300 s from `approvedAt`, SHALL be consumable once, and SHALL match the permission and not exceed the granted amount or percent.

#### Scenario: Boundary
- **WHEN** `consume` is called at 299 s and at 301 s
- **THEN** the results SHALL be the approval and `APPROVAL_EXPIRED`

#### Scenario: Second use
- **WHEN** the same approval is consumed twice
- **THEN** the second result SHALL be `APPROVAL_USED`

#### Scenario: Larger request than granted
- **WHEN** an approval for percent `"10"` is consumed for percent `"15"`, and one for permission `sale.discount.apply` for `return.create`
- **THEN** both SHALL be `APPROVAL_MISMATCH`

#### Scenario: Restart loses unused approvals
- **WHEN** the broker is recreated
- **THEN** an unused approval SHALL be unknown (`APPROVAL_UNKNOWN`) and its audit event SHALL still be in the event log

### Requirement: The audit event is written first
`grant` SHALL write the event `APPROVAL_GRANTED` through `recordUploadedEvent` (kind `AUDIT_EVENT`) before returning an approval; a failed write SHALL refuse the approval. The scope SHALL be `ONLINE` when the last confirmed authenticated reply is at most 60 s old and `OFFLINE` otherwise. A refused attempt SHALL be recorded as a local event `APPROVAL_REFUSED` with the reason code and no PIN, which is not uploaded in Phase 2.

#### Scenario: Offline approval event
- **WHEN** a supervisor approves with the last confirmed poll 2 hours ago
- **THEN** the queue SHALL hold 1 `AUDIT_EVENT` entry with `type` `APPROVAL_GRANTED` and `payload.scope` `OFFLINE`, with `approvalId`, `permission`, `approverId`, `requesterId`, `context`, `saleId` and the percent, and no PIN or verifier

#### Scenario: Online approval
- **WHEN** the last confirmed poll was 30 s ago
- **THEN** `payload.scope` SHALL be `ONLINE`

#### Scenario: Event write fails
- **WHEN** the store fails the write
- **THEN** `grant` SHALL return `AUDIT_WRITE_FAILED` and no approval SHALL exist

#### Scenario: Refusals are local
- **WHEN** a grant is refused with `APPROVER_LIMIT`
- **THEN** the event log SHALL hold `APPROVAL_REFUSED` with that code, the queue SHALL be unchanged and no PIN text SHALL be in the entry

#### Scenario: Shown on reconnection
- **WHEN** the queue is drained to the in-memory server of E5 after an offline approval
- **THEN** the server SHALL hold the `AUDIT_EVENT` item (the report that reads it is P19 on the terminal and P20 in the cloud)

### Requirement: The dialog is keyboard-first and accessible
The approval dialog SHALL list the supervisors (operators holding `approval.grant`, other than the requester), filter by typing, take the supervisor PIN in a password field, trap focus, close on Escape and restore focus, show the lock countdown and the standard refusal, and never show the PIN.

#### Scenario: Keyboard only
- **WHEN** a test types a name prefix, presses ArrowDown, Enter, types the PIN and Enter
- **THEN** the dialog SHALL resolve with the approval

#### Scenario: Escape
- **WHEN** Escape is pressed
- **THEN** the dialog SHALL resolve with null and focus SHALL return to the opener

#### Scenario: Requester not listed
- **WHEN** the requester also has `approval.grant`
- **THEN** the requester SHALL not appear in the list
