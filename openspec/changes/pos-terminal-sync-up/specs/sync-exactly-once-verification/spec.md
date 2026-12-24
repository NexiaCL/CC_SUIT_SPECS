# Capability: sync-exactly-once-verification

Proof that the real client keeps exactly one record per sale at each hop over a hostile link (risk R-3), the 200 offline sales count (acceptance criterion 2 of increment 2, unit level; the full run is P23), the kill sweep, two hops, contract fidelity, the privacy rules and the browser profile. Design D13. The E5 reference driver is test-only and not exported, so the real client is the subject. Tests live in `packages/sync-core/src/client/__tests__/`; the receiver adapter is `__tests__/support/receiver-http.ts`.

## ADDED Requirements

### Requirement: Receiver adapter over the E5 in-memory server
A test-only `HttpPort['fetch']` SHALL route a request to a method of `SyncServerUnderTest.receiver` (optionally wrapped by `createChaosTransport`) by method and path through the 9 rows of `contracts/sync-v1/routes.json`, SHALL supply a `CallerContext` of `nodeType` `terminal` with the test identity, SHALL turn a `SyncReply` into an `HttpResponse` (status, headers, JSON text), and SHALL turn a chaos network failure into a rejected promise. When the answers of an upload are a permutation of the request keys (a reordered batch) it SHALL return them in the order of the client's request; any other answer is passed through unchanged. It SHALL NOT be part of the package barrel or the browser build. It SHALL import nothing from `conformance/` (the receiver is passed in by the test file), because the outside-src guard of E5 forbids it for every file of `src` that is not a `.test.ts`.

#### Scenario: Route table
- **WHEN** the adapter is called for each of the 4 routes the client uses and for the 5 recall routes
- **THEN** the 4 SHALL reach the right receiver method and the 5 SHALL answer 404 `NOT_SUPPORTED` at a `CLOUD` receiver

#### Scenario: Reordered batch answered in request order
- **WHEN** the chaos plan reorders the items of a batch of 5 and the receiver answers in the reordered order
- **THEN** the adapter SHALL return the 5 answers in the order of the client's request and the client SHALL accept the response

#### Scenario: Faults surface as failures
- **WHEN** the chaos plan drops a response
- **THEN** the adapter SHALL reject, and the receiver SHALL hold the processed items

#### Scenario: Not bundled
- **WHEN** the terminal production build is inspected
- **THEN** it SHALL contain no text of `receiver-http`

### Requirement: Two hundred offline sales (criterion 2, unit level)
With the fetch rejecting every call (offline), 200 sales SHALL be completed with P01 `completeSale` over `createInMemoryStore` (200 `SALE` entries with sequences 1 to 200). When the link returns, the client SHALL upload them and the cloud receiver SHALL hold exactly 200 `SALE` items. A replay of the same requests SHALL leave 200.

#### Scenario: Offline then online
- **WHEN** 200 sales are completed while every call fails, the fake clock advances through 3 backoff cycles, and the link then works
- **THEN** the receiver SHALL hold 200 `SALE` items, `highWaterMark` SHALL be 200, `openGapCount` 0, no alert, `counts()` SHALL be `{pending: 0, inFlight: 0, awaitingCloud: 0, quarantined: 0, acknowledged: 200}`, and the uploads SHALL be 2 requests of 100 items

#### Scenario: Replay by hand
- **WHEN** the two requests of the run are sent again through the adapter with new batch ids
- **THEN** all 200 answers SHALL be `ALREADY_KNOWN` and the receiver SHALL still hold 200

#### Scenario: Failures while offline do not touch entries
- **WHEN** the 200 sales wait through 40 failed cycles
- **THEN** no entry SHALL be quarantined and every entry SHALL still carry its original key and body

### Requirement: Chaos over a hostile link (R-3)
With a chaos plan of 20 percent drop-request, 20 percent drop-response, 20 percent duplicate and reordering of every batch, for each seed 1 to 20, the client SHALL upload 200 scripted sales (a fake clock advances to the next timer until the queue is empty; a budget of 5,000 timer steps fails the test) and the receiver SHALL hold exactly 200 `SALE` items, with `highWaterMark` 200, no alert, no quarantined entry and no duplicate.

#### Scenario: Cloud receiver, 20 seeds
- **WHEN** the run executes for the seeds 1 to 20 against a `CLOUD` receiver
- **THEN** each run SHALL end with 200 items, mark 200, 0 alerts, `counts()` with `quarantined` 0 and `acknowledged` 200

#### Scenario: Branch receiver, 20 seeds
- **WHEN** the run executes for the seeds 1 to 20 against a `BRANCH` receiver with `drainRelay(cloud)` between steps and the client polling the status query
- **THEN** each run SHALL end with 200 items at the branch and 200 at the cloud with equal canonical bodies and all 200 entries at level 2

#### Scenario: Each fault happened
- **WHEN** the chaos log of seed 1 is read
- **THEN** it SHALL contain at least one of each of `DROP_REQUEST`, `DROP_RESPONSE`, `DUPLICATE_REQUEST` and `REORDER_ITEMS`

#### Scenario: Same seed, same run
- **WHEN** a run is repeated with the same seed
- **THEN** the sequence of requests and the final state SHALL be identical

#### Scenario: Two parallel clients are not needed
- **WHEN** the client is started twice over the same store by mistake
- **THEN** both SHALL end with 200 items at the receiver (the receiver's `ALREADY_KNOWN` covers it) and no entry SHALL be quarantined

### Requirement: Kill at every port call
A counting proxy over the store and the fetch SHALL fail the n-th port call with `KILLED`. A dry run SHALL count the calls for 20 sales; the run SHALL be repeated for every n; after each kill a new client SHALL start over `store.reopen()` and the same receiver and run to completion.

#### Scenario: Sweep
- **WHEN** the sweep runs for 20 sales against a `CLOUD` receiver
- **THEN** every run SHALL end with exactly 20 `SALE` items, mark 20, all 20 entries at level 2, no quarantined entry and no alert

#### Scenario: Sweep against the branch
- **WHEN** the sweep runs against a `BRANCH` receiver with `drainRelay(cloud)` after the restart
- **THEN** every run SHALL end with 20 items at the branch and at the cloud, and all entries at level 2 after the status polls

#### Scenario: Sweep size is reported
- **WHEN** the dry run finishes
- **THEN** the number of port calls SHALL be written to the test output and SHALL be at least 40

#### Scenario: Kill inside the answer transaction
- **WHEN** the kill happens at the n-th store call of the transaction that applies the answers
- **THEN** after the restart either all answers of that response are applied or none, and the receiver SHALL hold each key once

### Requirement: Restored terminal during a run
When the store is replaced halfway by an older copy, the client SHALL recover the counter and the run SHALL end without a sale lost at the receiver and without `UUID_MISMATCH`.

#### Scenario: Restore after sale 25
- **WHEN** the terminal sold and uploaded 30 sales, its store is replaced by a copy that holds sales 1 to 25 (all at level 0), the client starts, and 15 more sales are completed
- **THEN** the receiver SHALL hold 45 `SALE` keys (the 30 and the 15 with sequences 31 to 45), exactly one `COUNTER_ROLLBACK` alert SHALL exist, and no `UUID_MISMATCH` alert

### Requirement: Level 1 entries are polled, not re-uploaded
The real client SHALL prove the E5 scenario "Level one entries are polled, not re-uploaded": entries at level 1 are never sent through route 1 again and are followed by the status query only.

#### Scenario: Three more cycles
- **WHEN** a `BRANCH` receiver acknowledged 10 entries at level 1, the cloud has not answered, and the client runs 3 more cycles 34 s apart (the poll time is 30 s with up to 10 percent jitter)
- **THEN** `storedWriteCount()` SHALL not grow, route 1 SHALL not be called for those keys, and route 2 SHALL be called 3 times

### Requirement: Hand-written validators match the E5 schemas
`parseUploadResponse`, `parseStatusResponse`, `parseHighWaterMarkResponse` and `parseErrorBody` SHALL accept every valid example of `contracts/sync-v1/examples/` for their schema and SHALL reject what the schema rejects. Ajv SHALL be used in test code only; `src/client` SHALL import no `ajv`, no `node:*`, and SHALL not use `eval` or `new Function`.

#### Scenario: Valid examples
- **WHEN** each valid example of the four response schemas is parsed
- **THEN** it SHALL be accepted by the hand-written validator and by Ajv

#### Scenario: Generated invalid variants
- **WHEN** 20 invalid variants are generated for each of the four response schemas (a missing member, a wrong type, a number out of range, an enum value outside its set)
- **THEN** the hand-written validator and Ajv SHALL agree on all 80 (both reject)

#### Scenario: Unknown members are ignored
- **WHEN** a valid example gets an extra member at the root and in each answer
- **THEN** the hand-written validator SHALL accept it (additive rule, E5 D1)

#### Scenario: Forbidden imports
- **WHEN** the imports of `src/client` outside `__tests__` are listed
- **THEN** they SHALL contain no `ajv`, no `node:` specifier and no `@cc-suit/pos-core`

### Requirement: No secret, body or card data in logs, events, errors or screens
No logger call, event-log payload, thrown error JSON, export text, status field or rendered text SHALL contain a queue entry body, a token, an `Authorization` value, a proof, a certificate, a CAF or a tender. The client SHALL NOT read tender records and SHALL NOT parse the body beyond `canonicalJson` and its hash.

#### Scenario: Canary
- **WHEN** a queue body holds `CANARY-7731`, a token `TOKEN-CANARY-55` is returned by the fake `cloudHeaders`, and a full run with failures, a quarantine and a defect finishes
- **THEN** the captured logger output, all event payloads, all error JSON, the export text and the rendered DOM text SHALL not contain either canary

#### Scenario: Error objects carry codes
- **WHEN** the client throws or rejects during the tests
- **THEN** the error SHALL have a `code` member and a message that holds no request or response text

#### Scenario: No tender access
- **WHEN** the store proxy records every repository call of a full run
- **THEN** no call to the tender repository SHALL appear

### Requirement: Browser profile and bundle
`src/client` SHALL compile under `tsconfig.browser.json` (`lib ES2022`, `types []`) with `strict`, `noUncheckedIndexedAccess` and `exactOptionalPropertyTypes`, with no `any`. `__tests__/` SHALL be excluded from that profile.

#### Scenario: Compiles
- **WHEN** `tsc -p packages/sync-core/tsconfig.browser.json --noEmit` runs
- **THEN** it SHALL exit 0

#### Scenario: No any
- **WHEN** the sources of `src/client` and `features/sync-status` are scanned for `: any`, `as any` and `<any>`
- **THEN** there SHALL be 0 matches

#### Scenario: Terminal build
- **WHEN** `npm run terminal:build` and `npm run check:terminal-build` run
- **THEN** both SHALL succeed and the bundle SHALL contain no `ajv`
