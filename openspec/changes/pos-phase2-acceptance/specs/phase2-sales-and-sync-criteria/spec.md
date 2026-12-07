# Capability: phase2-sales-and-sync-criteria

Phase 2 criteria 1 to 4 of `04-roadmap.md` section 6, named P-1 to P-4. Run recipes in `design.md` D3, D4, D6. Each criterion writes `reports/<date>-criterion-P-0N.md`.

## ADDED Requirements

### Requirement: P-1 Sale offline, 200 sales stored exactly once
With the network between the terminal and every receiver cut at the start, the harness SHALL complete 200 scripted sales (scan, quantity edit, weighted item, discount, void line, tender, receipt) on the real SQLite adapter, the scan set taken from the catalogue replicated through the real K4 feed. Coverage rule: each of quantity edit, weighted item, discount and void line SHALL appear in at least 20 sales. After the network returns, the cloud sync database SHALL hold exactly 200 distinct sales for the terminal, in both topologies (branch server in the middle, and terminal direct to the cloud). The sum of the 200 sale totals at the terminal SHALL equal the sum at the cloud as exact decimal strings, and the count of K5 sale events SHALL equal 200.

#### Scenario: Topology with a branch server
- **WHEN** the 200 sales are made offline and the network is restored
- **THEN** the terminal queue SHALL end with 200 entries at ack level 2, the branch ingest SHALL hold 200, the cloud sync SHALL hold 200, the high-water mark SHALL be 200, `openGapCount` 0 and no alert

#### Scenario: Topology without a branch server
- **WHEN** the same run uses the direct path
- **THEN** the cloud SHALL hold 200 with every entry at ack level 2 (0 to 2 directly)

#### Scenario: Coverage of the scripted actions
- **WHEN** the generated scripts are counted
- **THEN** quantity edit, weighted item, discount and void line SHALL each appear in at least 20 sales and the report SHALL print the four counts

#### Scenario: Selling never waited for the network
- **WHEN** the per-sale time during the offline phase is measured
- **THEN** the report SHALL print p50, p95 and maximum of sale completion time, and no sale SHALL have failed with a network error (0 of 200)

#### Scenario: Totals match
- **WHEN** the oracle sums the sale totals at the terminal and at the cloud
- **THEN** both SHALL be equal as decimal strings

#### Scenario: A receiver that drops everything is caught
- **WHEN** the control run uses a receiver that acknowledges and discards
- **THEN** the cloud count check SHALL report 0 of 200 and the verdict of the control SHALL be detected

#### Scenario: Scan-to-line measured on the way (P-8 input)
- **WHEN** each scan of the run is timed from the scan event to the line in the sale
- **THEN** the samples SHALL be written to the data file used by P-8

### Requirement: P-2 Idempotency under replay, kill and key reuse
Over the 200 sales of P-1 the harness SHALL (a) re-send every batch three times, once with the same `batchId` and twice with new ones; (b) kill the terminal process at 12 named transport points (before send, after send before response, after response before the local acknowledgement, after the local acknowledgement, at the first, a middle and the last batch), at every await point counted by a dry run of the upload driver, and at 100 seeded random instants; (c) replay the journal; and (d) send a key already stored with a different payload. After each variant the cloud SHALL hold exactly one record per key and 200 in total.

#### Scenario: Resent batches
- **WHEN** each batch is sent 3 more times
- **THEN** every item SHALL answer `ALREADY_KNOWN`, the cloud count SHALL stay 200 and no row SHALL change (compared by a table checksum before and after)

#### Scenario: Kill at every counted point
- **WHEN** the dry run counts N await points and the upload is killed once at each, restarting the terminal over the same SQLite file
- **THEN** after every restart the upload SHALL complete with exactly 200 sales at the cloud, no duplicate, no quarantine and no alert, and the report SHALL print N

#### Scenario: Kill at random instants
- **WHEN** 100 kills at seeded instants are applied during a 200-sale upload (each followed by restart and resume)
- **THEN** the final cloud count SHALL be 200 and the report SHALL list the instants and the number of restarts

#### Scenario: Journal replay
- **WHEN** the terminal event log is replayed into the queue after a full upload
- **THEN** no new upload entry SHALL be created for a sale that is already at level 2

#### Scenario: Key reused with a different payload
- **WHEN** an item with an existing key and a different `bodySha256` is sent
- **THEN** the answer SHALL be `REJECTED KEY_REUSED_DIFFERENT_PAYLOAD`, the stored record SHALL be unchanged, and the alert `KEY_REUSED_DIFFERENT_PAYLOAD` SHALL exist in the alert feed

#### Scenario: Same sequence, different UUID
- **WHEN** an item with an existing terminal id and sequence but another UUID is sent
- **THEN** the answer SHALL be `REJECTED UUID_MISMATCH` and the alert `UUID_MISMATCH` SHALL exist

#### Scenario: Restored terminal
- **WHEN** the terminal store is replaced by a copy taken after sale 120 and the terminal reconnects
- **THEN** the alert `COUNTER_ROLLBACK` SHALL be raised once, the terminal SHALL continue above the high-water mark, and no `UUID_MISMATCH` alert SHALL appear; with the counter recovery skipped (control run) the `UUID_MISMATCH` alerts SHALL appear

#### Scenario: Both hops
- **WHEN** the chaos plan of the E5 suite (drop request 20%, drop response 20%, duplicate 20%, reorder) is applied on the real transports for seeds 1 to 20 through the branch server
- **THEN** every seed SHALL end with exactly 200 at the branch and 200 at the cloud with identical canonical bodies

### Requirement: P-3 Price and unit correctness
Each sale line SHALL store presentation id, quantity in the sold unit and in the base unit, price list, price version, tax category and master version (contract C5), read back from SQLite and from the cloud record. For 3 sold units of the 250 g butter presentation the base quantity SHALL equal 0.75 kg as a decimal (3 times 0.250). The price version stamped SHALL equal the `row_version` of the price entry that the master served for that sale's time, and the master version SHALL equal the replica cursor sequence at the sale.

#### Scenario: Butter
- **WHEN** 3 units of the 250 g presentation are sold
- **THEN** the line SHALL hold quantity 3 in the sold unit and base quantity equal to 0.75 kg (decimal equality, not string equality), with all six stamps non-null

#### Scenario: Weighted item
- **WHEN** 0.730 kg of a per-kilogram item is sold at a seeded price
- **THEN** the line total SHALL equal the oracle's rounded product using the tenant rounding rule read from the master, and the base quantity SHALL be 0.730 kg

#### Scenario: Stamps match the master
- **WHEN** 50 seeded lines are compared with the master
- **THEN** for every line the price version SHALL equal the master's `row_version` for that price entry and the master version SHALL equal the cursor of the replica at the sale time (0 mismatches of 50)

#### Scenario: Changed price is stamped with the new version
- **WHEN** the price of a product is changed in the master, the terminal applies it, and the product is sold
- **THEN** the line SHALL carry the new price version, and a line sold before the change SHALL keep the old one

### Requirement: P-4 Totals equal the document totals over 1,000 baskets
For 1,000 seeded mixed baskets (1 to 30 lines, unit and weighted items, discounts, at least 3 tax categories), the total displayed by the terminal SHALL equal the document total derived by the fiscal port, through the test signer and through the real local MFL instance, so 2,000 comparisons. The oracle SHALL recompute line totals, tax and the five equalities independently. A mismatch SHALL block the document: 10 deliberately tampered totals (one smallest currency unit different) SHALL each be blocked.

#### Scenario: No mismatch
- **WHEN** the 1,000 baskets run through the test signer and the local instance
- **THEN** mismatches SHALL be 0 of 2,000, and the oracle total SHALL equal the displayed total in every basket

#### Scenario: Tampered totals are blocked
- **WHEN** 10 baskets are altered so the displayed total differs by one smallest unit
- **THEN** the sale SHALL not complete with that document (the blocked state of P01), a journal entry SHALL hold both totals, and 10 of 10 SHALL be detected

#### Scenario: Tax category coverage
- **WHEN** the generated baskets are counted by tax category
- **THEN** at least 3 categories SHALL each appear in at least 100 baskets

#### Scenario: Rounding boundary cases
- **WHEN** 20 hand-made baskets of half-up boundary prices (x.5 of the smallest unit) are included
- **THEN** all 20 SHALL match the oracle in both signers

#### Scenario: Statement of the bound
- **WHEN** the report is written with 0 mismatches
- **THEN** it SHALL state the bound of 0.3% per basket at 95% confidence (3 of 1,000) and call it a bound, not zero risk
