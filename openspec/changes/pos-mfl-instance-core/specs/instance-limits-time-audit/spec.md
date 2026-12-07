# Capability: instance-limits-time-audit

`packages/mfl-core/src/{limits,audit}/` and the time, restore and revocation steps of the engine. Detail in `design.md` D4. All limit values are labelled placeholders.

## ADDED Requirements

### Requirement: Per-credential limits
The engine SHALL refuse a document whose `totals.total` exceeds `maxAmount` (`LIMIT_AMOUNT_EXCEEDED` with `limit` and `requested`), a document kind outside `allowedKinds` (`DOCUMENT_KIND_NOT_ALLOWED`), and more than `maxPerMinute` signs per terminal in a 60-second sliding window (`RATE_LIMITED` with `retryAfterSeconds` at least 1). Defaults SHALL be `maxAmount` `"10000000"`, `maxPerMinute` 60 and the three kinds.

#### Scenario: Amount
- **WHEN** `maxAmount` is `"1000"` and the total is `"1000.000001"`
- **THEN** the answer SHALL be `LIMIT_AMOUNT_EXCEEDED` with both values as Decimal strings, and `"1000"` exactly SHALL pass

#### Scenario: Rate window
- **WHEN** `maxPerMinute` is 2 and three signs arrive at seconds 0, 10 and 20
- **THEN** the third SHALL be `RATE_LIMITED` with `retryAfterSeconds` 40, and a sign at second 61 SHALL pass

#### Scenario: Rate is per terminal
- **WHEN** terminal A is at its limit and terminal B signs
- **THEN** B SHALL pass

#### Scenario: Kind
- **WHEN** `allowedKinds` is `["receipt"]` and an invoice is sent
- **THEN** the answer SHALL be `DOCUMENT_KIND_NOT_ALLOWED` and nothing SHALL be consumed

### Requirement: The instance time wins
The document `issuedAt` SHALL be the instance clock. A time before the latest signature of the same kind SHALL answer `CLOCK_ANOMALY` (`earlier_than_last_signature`). When a trusted-time anchor exists and `now` differs from it by more than `maxClockSkewSeconds` (default 300, placeholder) the answer SHALL be `CLOCK_ANOMALY` (`far_from_trusted_time`).

#### Scenario: Terminal time ignored
- **WHEN** the request draft has `issuedAt` one hour earlier than the instance clock
- **THEN** the signed document SHALL carry the instance time

#### Scenario: Clock moved back
- **WHEN** the clock is set one second before the last signature
- **THEN** the answer SHALL be `CLOCK_ANOMALY` with the reason, and no number SHALL be consumed

#### Scenario: Far from the anchor
- **WHEN** the anchor is T and `now` is T + 301 seconds, then T + 300 seconds
- **THEN** the first SHALL be refused and the second SHALL pass

### Requirement: Revocation and restore stop signing, reads continue
With the revoked flag every sign SHALL answer `INSTANCE_REVOKED`. With the restore-pending flag every sign SHALL answer `LEASE_EXPIRED` with `details.reason: "restore_pending_renewal"`. `consult`, `folioStatus`, `reconcile` and `submissionStatus` SHALL continue to answer in both cases.

#### Scenario: Revoked
- **WHEN** the flag is set and a sign and a consult are sent
- **THEN** the sign SHALL be `INSTANCE_REVOKED` (403, `other_instance`) and the consult SHALL answer

#### Scenario: Restore pending
- **WHEN** the restore flag is set and the lease is otherwise valid
- **THEN** the sign SHALL be `LEASE_EXPIRED` with the reason and `folioStatus` SHALL answer

### Requirement: Hash-chained audit
Each signature SHALL append one audit entry whose hash is the SHA-256 of the delimiter form of E6 D3 over the previous hash and the entry fields. `verifyAuditChain` SHALL return the first bad `seq` or null. Selected refusals SHALL be audited with `result: 'refused'` in a separate transaction, at most one entry per terminal and code per 60 seconds.

#### Scenario: Unchecked signature is marked
- **WHEN** the registry fake is unreachable and a receipt is signed with `inDoubt` false
- **THEN** the audit entry SHALL have `event` `document.signed.unchecked` and the signed count query of the kill test SHALL count both events

#### Scenario: Chain verifies and detects tampering
- **WHEN** 200 signatures are made and then one `document_hash` is changed directly in the database (as migrator, in the test)
- **THEN** the chain SHALL verify before the change and `verifyAuditChain` SHALL return that `seq` after it

#### Scenario: Refusal audit is bounded
- **WHEN** 1,000 requests with an amount over the limit arrive from one terminal within 10 seconds
- **THEN** exactly one `refused` entry SHALL exist for that (terminal, code) in that minute

#### Scenario: Error atomicity
- **WHEN** a refused request is followed by a `folioStatus` and a `consult`
- **THEN** the counter, document count and outbox count SHALL be unchanged (only the audit chain may have grown)

#### Scenario: Append-only grants
- **WHEN** the application role runs `UPDATE audit_entry` or `DELETE FROM audit_entry`
- **THEN** both SHALL fail with a permission error
