# Capability: lease-and-ledger

`services/fiscal-config/src/{leases,ledger}/`, changelog `numbering/0100` and `0101`. Operations: `listLeases`, `getLease`, `grantLease`, `revokeLease`, `getLedgerSummary`, `listLedgerEntries`, `annulNumbers`; domain functions `requestLease`, `returnLease`, `evaluateLeases`. Detail in `design.md` D2, D5, D6. Risk R-1 guard (b). Splitting one CAF between instances is a user statement, UNCONFIRMED (OQ-3), with the fallback `allowCafSplit` false.

## ADDED Requirements

### Requirement: Grants are exclusive by construction and by constraint
`grantLease` SHALL allocate from the free ranges of the CAFs of the entity, environment, type and series inside one transaction after locking the CAF rows in id order, SHALL insert the lease and schedule the delivery, and SHALL refuse with `NO_NUMBERING_CAPACITY` when no CAF has room. The database SHALL refuse an overlapping held range with an exclusion constraint.

#### Scenario: Sequential grants
- **WHEN** a CAF of 1 to 1,000 receives three grants of 100 for three instances
- **THEN** the ranges SHALL be 1 to 100, 101 to 200 and 201 to 300

#### Scenario: Concurrent grants
- **WHEN** 20 concurrent `grantLease` calls of size 100 target a CAF of 1 to 1,000 (database test)
- **THEN** exactly 10 SHALL succeed, 10 SHALL answer `NO_NUMBERING_CAPACITY`, the 10 ranges SHALL partition 1 to 1,000 with no overlap, and a `low_balance` critical alert SHALL be open

#### Scenario: Constraint without the service
- **WHEN** raw SQL inserts a lease whose held range overlaps an existing one
- **THEN** the insert SHALL fail with SQLSTATE 23P01 (exclusion violation)

#### Scenario: One active lease per type
- **WHEN** an instance with an active lease of type 39 requests another
- **THEN** the answer SHALL be 409 `LEASE_CONFLICT`

#### Scenario: Split switch
- **WHEN** `allowCafSplit` is false and a CAF already has a lease for instance A
- **THEN** a grant for instance B on that CAF SHALL not use it and SHALL answer `NO_NUMBERING_CAPACITY` if no other CAF has room

#### Scenario: Revoked or inactive instance
- **WHEN** the instance is `revoked` or not `active`
- **THEN** the answer SHALL be 409 `INSTANCE_NOT_ACTIVE`

#### Scenario: Expiry in the past
- **WHEN** a grant carries an `expiresAt` that is not after the time of the request
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` with pointer `/expiresAt`, and no lease, no ledger row and no audit entry SHALL be written

#### Scenario: Suspended tenant
- **WHEN** the tenant is suspended
- **THEN** every grant and request SHALL be refused with `TENANT_SUSPENDED` and no number SHALL be allocated

### Requirement: Defaults for lease size and life are explicit
When the request omits them, the size SHALL be the tenant default or 10,800, and the expiry SHALL be 604,800 seconds after issue for `local` and `standby` and 2,592,000 for `cloud`. 10,800 is the illustrative sizing of doc 3 section 7.4 (6 x 500 x 3 x 1.2), not a requirement.

#### Scenario: Recomputed
- **WHEN** a test computes 6 * 500 * 3 * 1.2
- **THEN** it SHALL equal the default size, and the expiries SHALL equal 7 x 86,400 and 30 x 86,400

### Requirement: Return, expiry and revoke keep numbers safe
`returnLease` SHALL shrink the held range to `[first, lastNumberUsed]` and free the tail only on a report by the instance. An expired lease that was never returned SHALL keep its held range. `revokeLease` SHALL keep the held range. `evaluateLeases(now)` SHALL move `active` leases past `expires_at` to `expired`.

#### Scenario: Return frees the tail
- **WHEN** a lease 1 to 100 is returned with `lastNumberUsed` 40
- **THEN** numbers 41 to 100 SHALL be available to a new grant, 1 to 40 SHALL not, and the lease state SHALL be `returned`

#### Scenario: Return with nothing used
- **WHEN** `lastNumberUsed` is null
- **THEN** the held range SHALL be empty and the whole range SHALL be available again

#### Scenario: Expired never returned
- **WHEN** a lease expires and is not returned
- **THEN** its full range SHALL stay unavailable, an `unused_balance_at_expiry` alert SHALL open, and `annulNumbers` for the unused tail SHALL succeed

#### Scenario: Revoked lease
- **WHEN** a lease is revoked
- **THEN** its range SHALL stay held and a new grant SHALL not receive any of it

#### Scenario: Repeat is safe
- **WHEN** `returnLease` is called twice with the same report
- **THEN** the second answer SHALL equal the first and no state SHALL change

### Requirement: Ledger constraints and summary
`ledger_entry` SHALL be unique on (entity, environment, type, series, number) and SHALL satisfy `number BETWEEN lease_first AND lease_last` with a composite foreign key to the lease. `getLedgerSummary.byState` SHALL sum to `total`. `annulNumbers` SHALL be all or nothing.

#### Scenario: Duplicate number
- **WHEN** raw SQL inserts two ledger entries for one number
- **THEN** the second SHALL fail with SQLSTATE 23505

#### Scenario: Number outside its lease
- **WHEN** raw SQL inserts an entry for number 150 under a lease 1 to 100
- **THEN** the insert SHALL fail with SQLSTATE 23514 or 23503

#### Scenario: Summary sums
- **WHEN** the summary of a CAF with all states populated is read
- **THEN** the sum of `byState` SHALL equal `total`

#### Scenario: All or nothing
- **WHEN** `annulNumbers` lists 3 ranges and one number is `accepted`
- **THEN** the answer SHALL be 409 `LEDGER_STATE_CONFLICT` with that number in `details.conflicts` and no number SHALL be annulled

#### Scenario: Feed idempotency
- **WHEN** the same `NumberAssigned` event is applied twice through `LedgerFeed`
- **THEN** one entry SHALL exist and its state SHALL be the same after both

### Requirement: The ledger feed is the operation `applyLedgerEvents` (S-1 amendment A-17)
The service SHALL serve `POST /v1/ledger/events` with the closed request of E7b (`events` 1 to 200), SHALL accept only `instanceCredential` of audience `mfl-fiscal-config`, subject kind `outbox` and scope `fiscal.ledger.write` (A-23), SHALL apply the five event types to the ledger and the alerts, SHALL be idempotent per `eventId` through `ledger_event_seen`, and SHALL answer 200 with one result per event in order. The `LedgerFeed` port and its fake SHALL stay as the testing seam of the domain function `apply`.

#### Scenario: Applied, duplicate and rejected in one request
- **WHEN** a request carries a new `NumberAssigned`, the same event again and a `NumberAssigned` for a number outside every lease
- **THEN** the results SHALL be `applied`, `duplicate` and `rejected` with code `INVALID_ITEM` in that order, one ledger entry SHALL exist, and the first two SHALL leave the same state

#### Scenario: Same eventId, other body
- **WHEN** an applied `eventId` is sent again with another `number`
- **THEN** the result SHALL be `rejected` with `INVALID_ITEM` and the ledger SHALL not change

#### Scenario: Submission states
- **WHEN** `SubmissionChanged` events with `status` `submitted`, then `accepted` arrive for an `assigned` number, and then `rejected` for the same number
- **THEN** the entry SHALL be `submitted`, then `accepted`, and the last event SHALL be `rejected` with `INVALID_ITEM` (transition not allowed), with the entry still `accepted`

#### Scenario: Orphan and skipped
- **WHEN** an `OrphanDetected` and a `NumberSkipped` (reason `duplicate_sale_key`) arrive for two numbers
- **THEN** the entries SHALL be `orphan` and `skipped`, an `orphan_detected` alert SHALL be open, and `annulNumbers` SHALL accept the skipped number

#### Scenario: Alert from the outbox
- **WHEN** an `AlertRaised` with `data.alertType` `outbox_oldest_unsent` arrives twice with different `eventId`
- **THEN** one alert of that type SHALL be open for its subject key

#### Scenario: Credential checks
- **WHEN** the request carries a credential of audience `mfl-outbox`, a credential of audience `mfl-fiscal-config` with `instance_kind` `cloud`, or a user token
- **THEN** the first and the third SHALL answer 401 `UNAUTHENTICATED` and the second 403 `SCOPE_VIOLATION`, and no event SHALL be applied

#### Scenario: Other tenant's entity
- **WHEN** an event names a legal entity of another tenant (invisible under forced RLS, so indistinguishable from an unknown entity)
- **THEN** its result SHALL be `rejected` with `INVALID_ITEM` and nothing SHALL change

### Requirement: The cloud instance row exists after activation
`ensureCloudInstance` SHALL create exactly one `cloud` instance for a tenant, idempotently, and the K1 `tenant-activated` hook SHALL call it.

#### Scenario: Activation creates it once
- **WHEN** `tenant-activated` is replayed twice for a tenant
- **THEN** one `instance` row of kind `cloud` with the deterministic id SHALL exist, `legal_entity_id` SHALL be null and `state` SHALL be `active`

### Requirement: Isolation
All tables SHALL be registered in the isolation harness and SHALL have forced RLS.

#### Scenario: Harness
- **WHEN** the isolation suite runs on `mfl_fiscal`
- **THEN** every table of this change SHALL pass the probes and the audit SHALL find no unregistered table

### Requirement: The expiry job runs on a schedule and from the command line
`runLeaseEvaluation` SHALL list the active tenants through the listing role `mfl_fiscal_job`, run `evaluateLeases` for each under `withTenant` on the application role, one transaction per tenant, and report counts. The scheduled handler SHALL be exported from the bundled `api.ts` and `npm run leases:evaluate` SHALL run it once.

#### Scenario: Listing role
- **WHEN** the listing role reads `tenant_state`
- **THEN** it SHALL see `tenant_id` and `status` of every tenant and nothing else: any other column or table, and any write, SHALL be refused with SQLSTATE 42501, and the role SHALL have no BYPASSRLS

#### Scenario: Job run
- **WHEN** two active tenants have due leases and a suspended tenant has one
- **THEN** the run SHALL expire the two, leave the suspended tenant's lease active, and a second run SHALL change nothing; a tenant that fails SHALL be counted and logged by error type only and SHALL NOT stop the tenants after it

