# Capability: local-lease-and-relay

`services/local-instance/src/{leases,relay}/`. Detail in `design.md` D5, D6, D7. Risk R-1 guard (e). Whole-disk restore is a stated residual risk detected after the fact by the central outbox (M09).

## ADDED Requirements

### Requirement: Lease install and need detection
`LeaseInstaller.install` SHALL refuse a set of leases that `checkLeaseSet` flags, SHALL refuse a `first` not above the sidecar high-water of an overlapped lease, SHALL call `store.installLease` and SHALL clear the restore flag. `LeaseNeeds` SHALL publish `leaseNeeded` for `none`, `expired`, `exhausted`, low balance and expiry within 24 hours, checked every 60 seconds.

#### Scenario: Install
- **WHEN** a lease 1 to 10,800 valid for 604,800 seconds is installed on an empty instance
- **THEN** `folioStatus` SHALL show `active`, `available` 10,800 and an audit event `lease.installed` SHALL exist

#### Scenario: Backward lease
- **WHEN** the sidecar high-water is 57 and a lease 40 to 100 is installed
- **THEN** it SHALL be refused

#### Scenario: Needs
- **WHEN** the lease has 2,160 of 10,800 remaining (20 percent), then 2,161
- **THEN** `leaseNeeded(low_balance)` SHALL be published for the first and not for the second, and one hour before expiry `leaseNeeded(expiring)` SHALL be published

#### Scenario: Exhausted
- **WHEN** the last number is signed
- **THEN** the next sign SHALL answer `LEASE_EXHAUSTED` and `leaseNeeded(exhausted)` SHALL be published

### Requirement: Restore is detected and fails closed
When the database `last_assigned` is below the sidecar value, or the sidecar HMAC fails, or the sidecar is missing while the database has history, the instance SHALL set `restore_pending` and sign nothing until a lease with `first` above the sidecar high-water is installed. A sidecar write failure after a commit SHALL make the next signs answer `INSTANCE_UNAVAILABLE`.

#### Scenario: Database restore
- **WHEN** a dump is taken at 0 signatures, 50 numbers are signed, the dump is restored and the instance restarts
- **THEN** every sign SHALL answer `LEASE_EXPIRED` with reason `restore_pending_renewal`, `consult` of a key signed before the dump SHALL answer `not_found`, and status SHALL list the blocker

#### Scenario: Renewal ends it
- **WHEN** a new lease 10,801 to 21,600 is installed after the restore and 100 receipts are signed
- **THEN** all numbers SHALL be in the new range and none SHALL equal a number of the 50 issued before the restore

#### Scenario: Tampered sidecar
- **WHEN** one byte of the sidecar is changed
- **THEN** the instance SHALL set `restore_pending` at the next check

#### Scenario: Sidecar unwritable
- **WHEN** the sidecar path is made read-only after a sign
- **THEN** the next sign SHALL answer `INSTANCE_UNAVAILABLE` and status SHALL list `custody_locked`

#### Scenario: Cost recorded
- **WHEN** 1,000 sequential signs run with and without the sidecar
- **THEN** the report SHALL record both p50 and p95 values (no pass threshold)

### Requirement: At-least-once relay in commit order
The relay SHALL send `pendingOutbox(100)` in commit order to `relayDocuments`, SHALL mark `stored` and `duplicate` acks as relayed, SHALL record `rejected` acks without retrying definitive codes, SHALL retry failures with backoff 5 s doubling to 300 s with jitter, and SHALL pause when revoked or without a token.

#### Scenario: Normal
- **WHEN** 250 documents are pending and the fake outbox stores all
- **THEN** three batches of 100, 100 and 50 SHALL be sent in order and `relay.backlog` SHALL be 0

#### Scenario: Maximum size
- **WHEN** 100 documents of 27,000 decoded bytes each are relayed
- **THEN** the request body SHALL be below 4,194,304 bytes (100 x 36,000 characters of base64 plus fields)

#### Scenario: Duplicate ack
- **WHEN** the outbox answers `duplicate` for 10 items
- **THEN** they SHALL be marked relayed and not sent again

#### Scenario: Definitive rejection
- **WHEN** an item is rejected with `NUMBER_CONFLICT`
- **THEN** it SHALL stay unrelayed with `last_error_code`, an audit event SHALL be written, no retry SHALL occur and status SHALL show it

#### Scenario: Outage and recovery
- **WHEN** the outbox is down for 10 minutes while 100 documents are signed, then returns
- **THEN** the same 100 SHALL arrive once each (the fake counts per `outboxId`), in order

#### Scenario: Status results
- **WHEN** `getSubmissionStatuses` returns `accepted` for a key
- **THEN** `submissionStatus` through the port SHALL return `accepted` for it

### Requirement: Settings come from the relay answer (S-1 amendment A-19)
`HttpSubmitter.settings()` SHALL return the `settings` member of the last 200 answer of `relayDocuments` that has the greatest `version`, and `null` before the first answer. `effectiveSettings()` SHALL return that value when present and the operator values `FAIL_CLOSED_ON_INDOUBT` and `HOLD_WINDOW_SECONDS` otherwise. The instance SHALL NOT call `getOutboxSettings`.

#### Scenario: Before the first answer
- **WHEN** the instance starts with `FAIL_CLOSED_ON_INDOUBT=true` and no relay answer yet
- **THEN** `settings()` SHALL be `null` and `effectiveSettings().failClosedOnInDoubt` SHALL be `true`

#### Scenario: First answer replaces the fallback
- **WHEN** the first answer carries `settings { failClosedOnInDoubt: false, holdWindowSeconds: 600, version: 3 }`
- **THEN** `effectiveSettings()` SHALL equal that member and a later answer with `version` 2 SHALL not replace it

#### Scenario: Failure keeps the cache
- **WHEN** the next call fails with a transport error or a 5xx
- **THEN** `settings()` and `effectiveSettings()` SHALL be unchanged

#### Scenario: No call to the settings operation
- **WHEN** the fake outbox server records every request of a relay run
- **THEN** no request to `/v1/outbox/settings` SHALL be recorded

### Requirement: Extension seam
`asLocalHost(host)` SHALL return the `LocalExtensionHost` when the server built the host and SHALL throw when `host.local` is missing. The three extension registrars SHALL keep their frozen signature.

#### Scenario: Backend seams
- **WHEN** a fake extension calls `setItemStore`, `setLeaseSink` and `setRole("standby")` during registration, and a second fake calls `setItemStore` after the server started
- **THEN** custody and the lease installer SHALL use the fake stores, the relay loop and the migration step SHALL stay off until `promotion.signal()`, and the late call SHALL throw

#### Scenario: Narrowing
- **WHEN** a registrar calls `asLocalHost` with the E6 fake host and with the server host
- **THEN** the first SHALL throw and the second SHALL return the services, and no file under `src/extensions/**` SHALL differ from the E6 stubs in this change
