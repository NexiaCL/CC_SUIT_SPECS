# Capability: sync-recall-claim

Store-wide recall of a suspended sale with a claim on the branch server. Rule from `docs/pos-platform/02-technical-architecture.md` section 6.6 (row "Suspended sale shared across terminals"): a recall takes a claim on the branch server; a terminal that cannot reach the server may recall only sales it suspended itself; the first claim wins and the second terminal is told. Details in `design.md` D12. All `[recall]` scenarios run against a receiver with role `BRANCH` only. Fixtures are those of `specs/sync-wire-contract`; the lease is 900 seconds; `now` is set by the hook `setNow`.

## ADDED Requirements

### Requirement: Publish a suspended sale
`publishSuspendedSale` SHALL let the owning terminal (caller node id equal to `terminalId`) publish `{saleId, terminalId, sequence, suspendedAt, version, summary}` with `version` an integer from 1 and `summary` an object of at most 4,096 bytes. A publish with a `version` not above the stored one SHALL answer 200 and change nothing. The published copy SHALL NOT be stored as a sale, SHALL NOT use the acceptance matrix, and SHALL have no ack level.

#### Scenario: [recall] Publish and list
- **WHEN** `asTerminal(T1)` publishes sale `U1` (sequence 5, version 1, summary `{"lines":3,"total":"4500.00"}`) and `asTerminal(T2)` lists
- **THEN** the list SHALL hold 1 entry with `saleId` `U1`, `terminalId` `T1`, `version` 1, `claim` `null`, and the same summary

#### Scenario: [recall] Older version is ignored
- **WHEN** version 2 is published and then version 1 and version 2 again
- **THEN** both later calls SHALL answer 200 and the list SHALL show version 2 with the summary of the first version-2 call

#### Scenario: [recall] Only the owner publishes
- **WHEN** `asTerminal(T2)` publishes a sale whose `terminalId` is `T1`
- **THEN** the answer SHALL be 403 `FORBIDDEN`

#### Scenario: [recall] Summary too large
- **WHEN** a summary of 4,097 bytes is published
- **THEN** the answer SHALL be 400 `INVALID_REQUEST`

#### Scenario: [recall] Store scope of the list
- **WHEN** a sale is published by `T1` in `STORE_1` and `asTerminal(T3, STORE_2)` lists
- **THEN** the list SHALL be empty, and with tenant `TEN_B` and the same store id it SHALL also be empty

#### Scenario: [recall] Matrix is not involved
- **WHEN** a sale is published and then `storedCount('SALE')`, the mark of `T1` and the alert list are read
- **THEN** they SHALL be 0, 0 and empty

### Requirement: First claim wins
`claimSuspendedSale` SHALL grant the claim to the first caller when no live claim exists, answering 200 `{outcome: 'GRANTED', claim}`; SHALL answer 200 `ALREADY_HELD_BY_YOU` for the same `claimId` from the holder and extend the lease from `now`; and SHALL answer 409 `{outcome: 'DENIED', holderTerminalId, claimedAt, leaseExpiresAt}` to any other claimant while the claim is live. A claim on an unknown or completed sale SHALL answer 404 `NOT_FOUND`. The `terminalId` of the body SHALL equal the caller's node id.

#### Scenario: [recall] Two terminals claim, the first wins
- **WHEN** at `2026-12-04T10:00:00.000Z` `T2` claims sale `U1` with claim `U101` and then `T3` claims it with claim `U102`
- **THEN** the first answer SHALL be 200 `GRANTED` with `leaseExpiresAt` `2026-12-04T10:15:00.000Z`, the second SHALL be 409 `DENIED` with `holderTerminalId` `T2`, `claimedAt` `2026-12-04T10:00:00.000Z` and `leaseExpiresAt` `2026-12-04T10:15:00.000Z`

#### Scenario: [recall] Same claim again extends the lease
- **WHEN** `T2` claims at 10:00:00.000Z and repeats the same `claimId` at 10:10:00.000Z
- **THEN** the second answer SHALL be 200 `ALREADY_HELD_BY_YOU` with `leaseExpiresAt` `2026-12-04T10:25:00.000Z`

#### Scenario: [recall] Fifty simultaneous claims
- **WHEN** 50 claims by 50 different terminals of the store are started without waiting
- **THEN** exactly 1 SHALL be `GRANTED` and 49 SHALL be `DENIED` naming the same holder

#### Scenario: [recall] Lease boundary
- **WHEN** `T2` holds a claim granted at 10:00:00.000Z and `T3` claims at 10:14:59.999Z and again at 10:15:00.000Z
- **THEN** the first attempt SHALL be 409 `DENIED` and the second 200 `GRANTED`, and the first claim SHALL read as `EXPIRED`

#### Scenario: [recall] Claim in the body names another terminal
- **WHEN** `asTerminal(T3)` posts a claim whose `terminalId` is `T2`
- **THEN** the answer SHALL be 403 `FORBIDDEN` and no claim SHALL exist

#### Scenario: [recall] Unknown sale
- **WHEN** a claim is posted for a sale id that was never published
- **THEN** the answer SHALL be 404 `NOT_FOUND`

#### Scenario: [recall] The list shows the live claim
- **WHEN** `T2` holds a live claim and `T3` lists
- **THEN** the entry SHALL show `claim` `{holderTerminalId: T2, claimedAt, leaseExpiresAt}`, and after the lease expires without renewal it SHALL show `claim` `null`

### Requirement: Release and complete are holder-only
`releaseClaim` SHALL end a live claim of the holder (state `RELEASED`) so that the sale can be claimed again. `completeClaim` SHALL end it (state `COMPLETED`) and remove the sale from the list. Any other caller, an unknown `claimId`, or a claim that already ended SHALL be answered 403 `FORBIDDEN` (not holder), 404 `NOT_FOUND` (unknown) or 200 with the same final state (repeat by the holder, idempotent).

#### Scenario: [recall] Release makes the sale claimable
- **WHEN** `T2` claims and releases, and `T3` claims
- **THEN** the claim of `T3` SHALL be `GRANTED`

#### Scenario: [recall] Complete removes the sale
- **WHEN** `T2` claims and completes
- **THEN** the list SHALL no longer hold the sale, and a claim by `T3` SHALL answer 404 `NOT_FOUND`

#### Scenario: [recall] Other terminal cannot release
- **WHEN** `T3` calls `releaseClaim` and `completeClaim` with the claim id of `T2`
- **THEN** both answers SHALL be 403 `FORBIDDEN` and the claim SHALL stay live

#### Scenario: [recall] Repeat by the holder is harmless
- **WHEN** `T2` calls `completeClaim` twice
- **THEN** both answers SHALL be 200 and the final state SHALL be `COMPLETED`

#### Scenario: [recall] Expired claim cannot complete
- **WHEN** `T2`'s lease has expired, `T3` holds a new claim, and `T2` calls `completeClaim` with its old claim id
- **THEN** the answer SHALL be 403 `FORBIDDEN` and the new claim SHALL stay live

### Requirement: Claims survive a restart and are tenant scoped
Claim state SHALL be durable and SHALL be partitioned by tenant and store.

#### Scenario: [recall] Restart keeps the claim
- **WHEN** `T2` holds a live claim, `restart()` runs, and `T3` claims
- **THEN** the answer SHALL be 409 `DENIED` naming `T2`

#### Scenario: [recall] Same sale id in two tenants
- **WHEN** tenant A and tenant B each publish sale `U1` and each claim it
- **THEN** both claims SHALL be `GRANTED`

### Requirement: Offline recall is a client rule, stated and not enforced
A terminal that cannot reach the branch server SHALL recall only a sale it suspended itself and SHALL take no claim. The contract SHALL document the residual risk: when the owning terminal resumes its own sale offline while another terminal holds the claim, two sales of one basket can be completed with two different keys.

#### Scenario: Residual risk is written in the contract README
- **WHEN** the docs test reads `contracts/sync-v1/README.md`
- **THEN** it SHALL contain a section `Recall: offline limit` that names the two rules above and states that the claimant's sale is a new sale with a new key

#### Scenario: The claim state is visible for review
- **WHEN** the in-memory server is asked for `hooks.claimLedger()` after `T2` completes a claim for a sale that `T1` later uploads as a completed `SALE`
- **THEN** the ledger SHALL show the claim state `COMPLETED` for that sale id so that a supervisor view (P08, P20) can pair the two
