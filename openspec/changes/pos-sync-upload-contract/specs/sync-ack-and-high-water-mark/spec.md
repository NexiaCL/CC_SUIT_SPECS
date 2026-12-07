# Capability: sync-ack-and-high-water-mark

Ack levels and their wire names, the status query, quarantine reasons, the high-water mark, counter recovery and gap confirmation. Rules from sections 6.3 (last paragraph), 6.5 rules 2 and 4, 6.8 of `docs/pos-platform/02-technical-architecture.md`, `design.md` D5 to D8. Fixtures are those of `specs/sync-wire-contract`.

## ADDED Requirements

### Requirement: Ack level names on the wire
`src/contract` SHALL export `ackLevelToWire` and `ackLevelFromWire` mapping the E4 integers 0, 1, 2 to `NOT_ACKNOWLEDGED`, `BRANCH_ACKNOWLEDGED`, `CLOUD_ACKNOWLEDGED` and back. A receiver with role `BRANCH` SHALL answer `BRANCH_ACKNOWLEDGED` and a receiver with role `CLOUD` SHALL answer `CLOUD_ACKNOWLEDGED`, for `ACCEPTED`, `ACCEPTED_WITH_GAP` and `ALREADY_KNOWN`, and only after the write is committed. The level a client stores SHALL never fall.

#### Scenario: Mapping vectors
- **WHEN** the vectors of `contracts/sync-v1/vectors/keys.json` section `ackLevels` run in both directions
- **THEN** 0 SHALL map to `NOT_ACKNOWLEDGED`, 1 to `BRANCH_ACKNOWLEDGED`, 2 to `CLOUD_ACKNOWLEDGED`, and the three names SHALL map back; `ackLevelFromWire('ACKNOWLEDGED')` and `ackLevelToWire(3)` SHALL throw `INVALID_ARGUMENT`

#### Scenario: [ack] Branch answers level 1
- **WHEN** a receiver with role `BRANCH` accepts `SALE` (`T1`, 1, `U1`)
- **THEN** the answer SHALL be `ACCEPTED` with `ackLevel` `BRANCH_ACKNOWLEDGED`

#### Scenario: [ack] Cloud answers level 2
- **WHEN** a receiver with role `CLOUD` accepts the same item (a store with no branch server)
- **THEN** the answer SHALL be `ACCEPTED` with `ackLevel` `CLOUD_ACKNOWLEDGED`

#### Scenario: [ack] Level reported on a replay after the relay
- **WHEN** the branch has accepted `SALE` (`T1`, 1, `U1`), `drainRelay(cloud)` has run and the cloud accepted it, and the terminal uploads the item again to the branch
- **THEN** the answer SHALL be `ALREADY_KNOWN` with `ackLevel` `CLOUD_ACKNOWLEDGED`

#### Scenario: [ack] Not acknowledged before the commit
- **WHEN** `failNextCommit()` is set, a batch is uploaded, and the same batch is uploaded again
- **THEN** the first request SHALL answer 503 with no answers, the second SHALL answer `ACCEPTED` for every item, and no answer SHALL ever show an item as known before the second request

#### Scenario: [ack] Acknowledged data survives a restart
- **WHEN** an item is accepted, `restart()` runs, and the item is uploaded again
- **THEN** the answer SHALL be `ALREADY_KNOWN` with the same level

#### Scenario: Client never lowers a level
- **WHEN** the client helper `nextAckLevel(stored, answered)` runs for (2, 1), (1, 1), (0, 2), (1, 2)
- **THEN** the results SHALL be 2, 1, 2, 2

### Requirement: Status query
`queryUploadStatus` SHALL accept 1 to 500 keys and answer one `StatusAnswer` per key in the same order: `UNKNOWN` (not held, level `NOT_ACKNOWLEDGED`), `KNOWN` with the level this receiver holds, or `REJECTED` with `rejectedBy` and `code`. It SHALL match the full key (kind, terminal id, sequence, UUID), SHALL raise no alert, and SHALL apply the same caller scope as upload.

#### Scenario: [ack] Unknown and known keys
- **WHEN** `T1` holds `SALE` 1 accepted and the query asks for sequences 1 and 2 (`U1`, `U2`)
- **THEN** the answers SHALL be `KNOWN` at the receiver's level and `UNKNOWN` at `NOT_ACKNOWLEDGED`

#### Scenario: [ack] Same sequence, other UUID is unknown
- **WHEN** the query asks for `SALE` (`T1`, 1, `U9`) while (`T1`, 1, `U1`) is held
- **THEN** the answer SHALL be `UNKNOWN` and the alert list SHALL stay empty

#### Scenario: [ack] Cloud refusal reaches the terminal through the branch
- **WHEN** the branch accepted `SALE` (`T1`, 3, `U3`), the relay sent it to a cloud whose validator refuses it, and the terminal queries the branch
- **THEN** the answer SHALL be `REJECTED` with `rejectedBy` `CLOUD` and `code` `VALIDATION_FAILED`

#### Scenario: [ack] Five hundred keys and five hundred and one
- **WHEN** a query holds 500 keys, and another holds 501
- **THEN** the first SHALL answer 500 entries and the second SHALL answer 400 `INVALID_REQUEST`

#### Scenario: [ack] Other terminal's keys
- **WHEN** `asTerminal(T1)` queries a key of `T2`
- **THEN** the answer for that key SHALL be `UNKNOWN` (a terminal learns nothing about another terminal)

### Requirement: Quarantine reason format
`src/contract` SHALL export `quarantineReason(origin, code)` and `parseQuarantineReason(text)`. The text SHALL be `<origin>:<CODE>` with origin `BRANCH` or `CLOUD` and one of the 9 reject codes, or origin `LOCAL` with `ITEM_TOO_LARGE` or `BODY_INVALID`: 20 strings in total. The string SHALL be stored unchanged in `UploadEntry.quarantineReason`. A transient failure SHALL NOT produce a reason.

#### Scenario: Twenty strings
- **WHEN** the test enumerates `QUARANTINE_REASONS`
- **THEN** it SHALL hold 20 unique strings (including `BRANCH:BODY_KIND_INVALID` and `CLOUD:BODY_KIND_INVALID`), each accepted by `parseQuarantineReason`, and `BRANCH:BODY_INVALID`, `LOCAL:UUID_MISMATCH`, `cloud:UUID_MISMATCH` and `CLOUD:` SHALL be refused with `INVALID_ARGUMENT`

#### Scenario: Stored unchanged by the queue port
- **WHEN** the type and runtime test enqueues an entry in `createInMemoryStore`, claims it, and calls `quarantine(entryId, quarantineReason('CLOUD', 'UUID_MISMATCH'), at)`
- **THEN** `list('QUARANTINED', {limit: 10})` SHALL return the entry with `quarantineReason` `CLOUD:UUID_MISMATCH`

#### Scenario: Quarantine after a branch acknowledgement keeps the level
- **WHEN** an entry at level 1 is quarantined with `CLOUD:VALIDATION_FAILED`
- **THEN** its `ackLevel` SHALL stay 1 and `purgeAcknowledged({olderThan: '2099-01-01T00:00:00.000Z'})` SHALL NOT delete it (this is the E4 rule "quarantine keeps the level", see `pos-terminal-store-contract` `local-store-ports`)

#### Scenario: Answer to action mapping
- **WHEN** the client helper `actionFor(answer, hop)` runs for `ACCEPTED`, `ALREADY_KNOWN`, `ACCEPTED_WITH_GAP`, `REJECTED` with `UUID_MISMATCH` at hop `BRANCH`
- **THEN** it SHALL return `{ack: level}`, `{ack: level}`, `{ack: level, confirmGaps: true}` and `{quarantine: 'BRANCH:UUID_MISMATCH'}`

### Requirement: High-water mark
`getHighWaterMark` SHALL return, per (tenant, terminal), the highest accepted `SALE` sequence (0 when none), the count of accepted `SALE` keys, `openGapCount`, up to 20 `openGaps` ranges in ascending order, and `asOf`. The mark SHALL be monotonic, SHALL ignore rejected items and non-`SALE` kinds, and SHALL be readable by the terminal itself and by a branch server of the same store only.

#### Scenario: [hwm] Unknown terminal
- **WHEN** `asTerminal(T1)` asks for its mark before any upload
- **THEN** the answer SHALL be `highWaterMark` 0, `acceptedSales` 0, `openGapCount` 0, `openGaps` empty

#### Scenario: [hwm] Mark follows accepted sales
- **WHEN** sequences 1, 2, 3 are accepted and a fourth item (sequence 4, `U4`) is rejected with `BODY_HASH_MISMATCH`
- **THEN** the mark SHALL be 3 and `acceptedSales` 3

#### Scenario: [hwm] Other kinds do not move the mark
- **WHEN** an `AUDIT_EVENT` with sequence 50 is accepted for a terminal whose accepted sales end at 3
- **THEN** the mark SHALL stay 3

#### Scenario: [hwm] The mark never falls
- **WHEN** the mark is 10 and a late item with sequence 5 fills a gap
- **THEN** the mark SHALL stay 10

#### Scenario: [hwm] Scope of the query
- **WHEN** `asTerminal(T1)` asks for the mark of `T2`, `asBranch(BR1, STORE_1)` asks for the mark of `T2` (bound to `STORE_1`), and `asBranch(BR1, STORE_1)` asks for a terminal bound to `STORE_2`
- **THEN** the answers SHALL be 403 `FORBIDDEN`, 200, and 403 `FORBIDDEN`

#### Scenario: [hwm] Invalid local counter
- **WHEN** `localLastSequence` is `abc`, `-1`, `1.5` or `9007199254740992`
- **THEN** each request SHALL answer 400 `INVALID_REQUEST`

### Requirement: Counter recovery after a restore
When `getHighWaterMark` receives `localLastSequence` lower than the mark, the receiver SHALL raise the alert `COUNTER_ROLLBACK` (severity `MEDIUM`, details `localLastSequence`, `highWaterMark`) once per (tenant, terminal, mark). The terminal SHALL then call `SaleRepository.raiseSequenceFloor(terminalId, highWaterMark)` and write an event log record in the same transaction. The client helper `recoverCounter(store, mark, localLast, at)` in the conformance folder SHALL implement exactly that for the reference driver.

#### Scenario: [hwm] Rollback raises the alert
- **WHEN** the mark of `T1` is 7 and the terminal asks with `localLastSequence` 4
- **THEN** the answer SHALL be 200 with `highWaterMark` 7, one alert `COUNTER_ROLLBACK` with severity `MEDIUM` and details `localLastSequence` 4 and `highWaterMark` 7 SHALL exist, and asking again with 4 SHALL not add a second alert

#### Scenario: [hwm] No alert when the counter is not behind
- **WHEN** the mark is 7 and the terminal asks with `localLastSequence` 7, then 9, then without the parameter
- **THEN** no alert SHALL exist

#### Scenario: Counter is raised above the mark
- **WHEN** the reference driver runs `recoverCounter` on an in-memory store whose last sequence is 4 with mark 7, and then creates a draft
- **THEN** `raiseSequenceFloor` SHALL return 7, the draft SHALL have sequence 8, and the event log SHALL hold one entry of type `COUNTER_RAISED` written in the same transaction as the raise (a fault on the second write SHALL leave the counter at 4)

#### Scenario: Higher of two marks
- **WHEN** the branch mark is 7, the cloud mark is 12, and the client helper `effectiveMark([7, 12])` runs
- **THEN** it SHALL return 12

### Requirement: Gaps are recorded, asked about and closed
For a first-time `SALE` with sequence `s` and mark `m`, the receiver SHALL answer `ACCEPTED_WITH_GAP` when `s > m + 1` and record `m+1 .. s-1` as gap numbers in state `OPEN`, stored as ranges. A late first-time `SALE` whose number is an `OPEN` or `PENDING` gap number SHALL be answered `ACCEPTED` and the number SHALL be `FILLED`. `confirmGaps` SHALL apply the resolutions of `design.md` D8 and answer `RECORDED`, `NOT_A_GAP` or `ALREADY_RESOLVED` per number. Only `SALE` has gaps.

#### Scenario: [gaps] Gap on a jump
- **WHEN** sequences 1, 2, 3 are accepted and then sequence 7 arrives
- **THEN** the answer for 7 SHALL be `ACCEPTED_WITH_GAP` with `gap` `{missingCount: 3, ranges: [{from: 4, to: 6}]}`, the mark SHALL be 7, and the mark answer SHALL list `openGaps` `[{from: 4, to: 6}]` with `openGapCount` 3

#### Scenario: [gaps] Late arrival fills the gap
- **WHEN** after the previous scenario sequence 5 arrives
- **THEN** the answer SHALL be `ACCEPTED` without `gap`, the mark SHALL stay 7, and `openGaps` SHALL be `[{from: 4, to: 4}, {from: 6, to: 6}]` with `openGapCount` 2

#### Scenario: [gaps] Gap on the first sale
- **WHEN** the first item ever received for `T1` has sequence 3
- **THEN** the answer SHALL be `ACCEPTED_WITH_GAP` with `gap` `{missingCount: 2, ranges: [{from: 1, to: 2}]}`

#### Scenario: [gaps] Large jump stays small
- **WHEN** the mark is 10 and sequence 1,000,011 is accepted
- **THEN** `missingCount` SHALL be 1,000,000, `ranges` SHALL be `[{from: 11, to: 1000010}]` (one range), and the response SHALL be under 1,024 bytes

#### Scenario: [gaps] Twenty ranges at most
- **WHEN** 25 separate gaps exist (accepted sequences 2, 4, 6 ... 50, so the missing numbers are 1, 3 ... 49)
- **THEN** the mark answer SHALL list 20 ranges and `openGapCount` SHALL be 25

#### Scenario: [gaps] Confirming cancelled numbers
- **WHEN** gaps 4 to 6 are open and the terminal confirms 4 `CANCELLED`, 5 `QUARANTINED` and 6 `NOT_COMPLETED`
- **THEN** the outcomes SHALL be `RECORDED` three times, `openGaps` SHALL be empty (4 and 5 closed, 6 pending), and `openGapCount` SHALL be 0

#### Scenario: [gaps] Pending number arrives later
- **WHEN** after the previous scenario sequence 6 arrives
- **THEN** the answer SHALL be `ACCEPTED` and no alert SHALL exist

#### Scenario: [gaps] Closed number contradicted
- **WHEN** number 4 was confirmed `CANCELLED` and a `SALE` with sequence 4 arrives
- **THEN** the answer SHALL be `ACCEPTED`, and one alert `GAP_CONTRADICTION` with severity `MEDIUM` and details `sequence` 4 SHALL exist

#### Scenario: [gaps] Lost number
- **WHEN** gap 5 is confirmed `LOST`
- **THEN** one alert `LOST_SEQUENCE` with severity `MEDIUM` and details `sequence` 5 SHALL exist, and 5 SHALL leave `openGaps`

#### Scenario: [gaps] Confirming something that is not a gap
- **WHEN** the terminal confirms sequence 2 (accepted) and sequence 20 (above the mark)
- **THEN** both outcomes SHALL be `NOT_A_GAP`; a second confirmation of the same closed number SHALL be `ALREADY_RESOLVED`

#### Scenario: [gaps] Other kinds have no gaps
- **WHEN** `AUDIT_EVENT` sequences 1 and 9 are accepted for `T1`
- **THEN** both answers SHALL be `ACCEPTED` and `openGapCount` SHALL stay 0

#### Scenario: [gaps] Gap resolution from the terminal's rows
- **WHEN** the client helper `resolutionFor(store, sequence)` runs on an in-memory store holding a `CANCELLED` sale (3), a `DRAFT` (4), a `COMPLETED` sale with a `PENDING` queue entry (5), a `COMPLETED` sale with a `QUARANTINED` entry (6) and no row for 7
- **THEN** it SHALL return `CANCELLED`, `NOT_COMPLETED`, `QUEUED`, `QUARANTINED`, `LOST`
