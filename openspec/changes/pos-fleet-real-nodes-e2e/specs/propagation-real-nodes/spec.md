# Capability: propagation-real-nodes

`web/e2e/fleet/propagation-real-nodes.spec.ts`: the 20 second report measured on real nodes (doc 3 section 6.12, roadmap acceptance criterion 11 in its fleet part). The final acceptance numbers belong to P23; this spec proves the measurement chain from the nodes to the dashboard and records the distribution. Design D4 and D5.

## ADDED Requirements

### Requirement: A master change reaches every online node within 20 seconds
After a master change that is visible to both stores (the smallest write the master allows, creating a product category with the master API), every online node of `R01` (two terminals, the branch server) and `R02` (one terminal) SHALL apply the new sequence, and the propagation report of the store SHALL show every measured sample at or below 20,000 ms.

#### Scenario: Hint path
- **WHEN** a master change happens with the gateway running, and the report is read 40 s later
- **THEN** for `R01` and `R02` `counts.measured` SHALL be 3 and 1 for the change, `measured.share_within_target` SHALL be 1 and `measured.max_ms` SHALL be at most 20,000

#### Scenario: Five changes, distribution recorded
- **WHEN** 5 master changes are made 15 s apart
- **THEN** the suite SHALL record p50, p95, the maximum and the share within 20 s over the 20 samples (4 nodes x 5 changes) in `e2e/fleet/reports/`, and every sample SHALL be at most 20,000 ms

#### Scenario: Excluded counts are reported by reason
- **WHEN** the report is read
- **THEN** it SHALL list `excluded_offline`, `excluded_clock` and `excluded_not_enrolled` counts, and the suite SHALL record them

### Requirement: The clock chain makes every sample usable
For the nodes of this suite the outcome `excluded_clock` SHALL be 0: a terminal behind the branch server sends `clockOffsetMs` derived from a cloud-estimated ack, the branch server sends its own offset from the ingest acks, and the terminal of `R02` uses its direct acks. A non-zero count SHALL fail the spec with a message that names the chain of P17 and P18.

#### Scenario: No clock exclusions
- **WHEN** the 5-change run finishes
- **THEN** `counts.excluded_clock` of both stores SHALL be 0 and the absolute `clockOffsetMs` of every node in the API SHALL be at most 1,000

#### Scenario: Failure message
- **WHEN** a test injects a node report with `clockOffsetMs` null into the checker function
- **THEN** the checker SHALL fail with a message naming `X-K9-Clock-Basis` and the heartbeat clock offset rule

### Requirement: The poll fallback meets the target with the hint channel down
With the gateway stopped, a master change SHALL still reach every online node within 20,000 ms of the commit through the derived poll interval, and the report SHALL show the share within 20 s for those samples.

#### Scenario: Gateway stopped
- **WHEN** the gateway process is stopped, one master change is made, and the report is read 40 s later
- **THEN** the samples of that change SHALL be 4 measured with `share_within_target` 1 and `max_ms` at most 20,000, or, if the measurement shows a shortfall, the spec SHALL fail with the measured maximum and the sum of the poll terms of the budget (P17 `checkPollBudget`) so the shortfall is reported (OQ-23)

#### Scenario: Gateway back
- **WHEN** the gateway is started again
- **THEN** the next change SHALL again be applied by the hint path with a lag at most the poll-path lag recorded before

### Requirement: Measurement is of the nodes, not the harness
The harness SHALL NOT write feed heads, cursors or heartbeats. The commit time SHALL come from the master through the dashboard's own resolution (`commit-time` route), not from the test clock.

#### Scenario: File feed is not used
- **WHEN** the real-mode backend configuration is read
- **THEN** `MASTER_FEED_URL` SHALL be set and `MASTER_FEED_FILE` SHALL not be used (the baseline file feed is for the simulator spec only)

#### Scenario: Samples resolve against the master
- **WHEN** the report is read right after a change
- **THEN** `master_unavailable` SHALL be false and no sample SHALL remain `pending` after 40 s
