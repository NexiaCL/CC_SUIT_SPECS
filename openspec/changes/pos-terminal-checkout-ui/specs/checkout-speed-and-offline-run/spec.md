# Capability: checkout-speed-and-offline-run

`features/checkout/testing`. Scan-to-line timing and the 200 offline sales of acceptance criteria 8 and 1. Design D7, D8.

## ADDED Requirements

### Requirement: Scan-to-line timing in process
A test SHALL build a catalogue of 50,000 presentations and 100,000 price entries, emit 200 scans through the fake scanner one after another, and measure from the scan event to the moment the signal holds the line and the store write has committed, for the in-memory store and for the Node SQLite adapter, printing `p50`, `p95` and `max` and writing them to the report.

#### Scenario: Bound
- **WHEN** the test runs on the reference machine
- **THEN** `p95` SHALL be at most 50 ms for each store (placeholder bound) and the three numbers SHALL be in the report

#### Scenario: The test is labelled
- **WHEN** the report is read
- **THEN** it SHALL state that the numbers are in-process, not a render measurement, that 50 ms is a placeholder and that the browser measurement belongs to the Playwright spec `scan-to-line-timing` of P23 with the 150 ms target of `architecture.md` OQ-16 (a placeholder)

#### Scenario: The measurement is not trivially zero
- **WHEN** a deliberately slowed store (10 ms per write) is used
- **THEN** the measured `p50` SHALL be at least 10 ms

### Requirement: 200 scripted sales offline
With the network cut (the `fetch` spy throws and the replica trigger is not started), 200 sales scripted by design D8 SHALL complete and be stored, and after the queue is drained through the E5 in-memory server it SHALL hold exactly 200 sales.

#### Scenario: Script counts
- **WHEN** the script is generated with seed 20261204
- **THEN** it SHALL contain 66 sales with a weighted line, 20 with a manual discount (4 of them approved 10 percent discounts), 28 with a voided line and 100 with two product lines

#### Scenario: Stored
- **WHEN** the run ends on the in-memory store and again on the SQLite store
- **THEN** each SHALL hold 200 `COMPLETED` sales with sequences 1 to 200 and no gap, 200 `sale.completed` events with a valid chain, and 200 `PENDING` queue entries at level 0 with 200 distinct keys

#### Scenario: Stamps and the butter case
- **WHEN** the lines of the 200 sales are checked
- **THEN** every active line SHALL carry the stamps of criterion 3, and the sale with the butter 3 x 250 g line SHALL show `baseQuantity` `"0.750000"`

#### Scenario: Totals match the port
- **WHEN** each sale's document is requested from the test signer
- **THEN** `verifyDocumentAgainstSale` SHALL return `MATCH` 200 times

#### Scenario: No network
- **WHEN** the run ends
- **THEN** the `fetch` spy SHALL have been called 0 times during the sales

#### Scenario: Arrival exactly once
- **WHEN** the queue is drained through the reference driver into the in-memory server
- **THEN** the server SHALL hold 200 `SALE` items, a second drain SHALL report 200 `ALREADY_KNOWN` and add none, and the high-water mark of the terminal SHALL be 200

#### Scenario: Restart in the middle
- **WHEN** the store is reopened after sale 100 and the script continues
- **THEN** the final counts SHALL be the same as an uninterrupted run

#### Scenario: Time guard
- **WHEN** the in-memory run takes more than 60 seconds or the SQLite run more than 120 seconds
- **THEN** the test SHALL fail (placeholders that catch a quadratic loop)

### Requirement: The completion helper is test-only
`testing/complete-with-test-signer.ts` SHALL exist only under `testing/`, SHALL not be imported by any non-test file, and SHALL follow the order tender, draft, sign, journal, verify, complete.

#### Scenario: Not in the bundle
- **WHEN** `check:terminal-build` runs after `terminal:build`
- **THEN** the bundle SHALL contain no module of `features/checkout/testing` and no test-signer module

#### Scenario: Order
- **WHEN** the helper runs against a spy store
- **THEN** the calls SHALL be `record` (tender), `appendRequest`, `sign`, `recordResponse`, `completeSale` in that order
