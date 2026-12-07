# Capability: phase2-till-credentials-store-criteria

Phase 2 criteria 5 to 10 of `04-roadmap.md` section 6, named P-5 to P-10. Values marked "per P0N" are read from that change's configuration at build time; the test reads them, never copies them into the test.

## ADDED Requirements

### Requirement: P-5 Till close rules
A blind close with a counted amount outside the variance limit (per P09) SHALL require a supervisor and a reason. A close while sales are not yet cloud-acknowledged SHALL be provisional. The totals of a closed till SHALL not change afterwards. The boundary SHALL be tested at the limit minus the smallest currency unit, at the limit, and at the limit plus the smallest unit.

#### Scenario: Inside the limit
- **WHEN** the counted amount differs from the expected by the limit minus one unit
- **THEN** the close SHALL complete without a supervisor

#### Scenario: Boundary at the limit
- **WHEN** the difference equals the limit
- **THEN** the behaviour SHALL equal the rule written in P09 (the report names the rule and the observed outcome; "outside" means strictly beyond the limit unless P09 says otherwise)

#### Scenario: Outside the limit
- **WHEN** the difference is the limit plus one unit
- **THEN** the close SHALL be refused until a supervisor with the permission approves and a non-empty reason is given, and the approval SHALL be audited

#### Scenario: Close with unsynced sales is provisional
- **WHEN** 5 sales of the shift are still at ack level 0 or 1 at close
- **THEN** the till SHALL be `provisional`, and after those sales reach level 2 and the reconciliation runs it SHALL become final

#### Scenario: Closed till totals do not move
- **WHEN** a sale or a till movement is attempted against the closed till, and late acknowledgements arrive
- **THEN** the attempt SHALL be refused and a checksum of the till totals before and after SHALL be equal

### Requirement: P-6 Returns and credit notes
A return of a sold presentation SHALL produce a credit note request linked to the original sale key, through the fiscal port. A return of a retired product SHALL be accepted inside the retention period (per P11) and refused one day after it. Boundaries SHALL be tested at the retention period minus one day and plus one day.

#### Scenario: Linked credit note
- **WHEN** a sold presentation is returned
- **THEN** the credit note request SHALL carry the original sale key, the port SHALL answer a document of the credit-note type, and the link SHALL be readable from the cloud record of the sale

#### Scenario: Retired product inside the period
- **WHEN** the product is retired in the master and the return is made at the retention period minus one day
- **THEN** it SHALL be accepted

#### Scenario: Retired product outside the period
- **WHEN** the return is made at the retention period plus one day
- **THEN** it SHALL be refused with the P11 code

#### Scenario: Return quantity above the sold quantity
- **WHEN** 4 units are returned from a sale of 3
- **THEN** it SHALL be refused

### Requirement: P-7 Offline credentials and approvals
A user revoked in the cloud while the terminal is offline SHALL be able to approve offline until the lease expires (the documented bound of risk R7) and SHALL be refused one second after the lease expiry. A supervisor override within limits SHALL be recorded and SHALL appear in the offline-approvals report after reconnection, at the terminal (P19) and in the cloud reporting (P20).

#### Scenario: Revoked user before the lease ends
- **WHEN** the cloud revokes the user, the terminal stays offline, and the user approves at lease expiry minus 1 s
- **THEN** the approval SHALL be accepted and recorded, and the report SHALL state that this is the documented bound

#### Scenario: Revoked user after the lease ends
- **WHEN** the same user approves at lease expiry plus 1 s
- **THEN** the approval SHALL be refused

#### Scenario: Override within limits
- **WHEN** a supervisor override inside the limit is made offline and the terminal reconnects
- **THEN** one row SHALL exist in the terminal offline-approvals report and one in the cloud report, with supervisor, amount, reason and time, 0 duplicates

#### Scenario: Override above limits
- **WHEN** an override above the limit is attempted
- **THEN** it SHALL be refused

#### Scenario: Revocation list reaches the terminal
- **WHEN** the terminal reconnects after the revocation
- **THEN** the revocation SHALL be applied before the next approval

### Requirement: P-8 Scan-to-line time, labelled
The scan-to-line samples collected during P-1 (at least 1,000 across the run, topping up with scripted scans to 1,000) SHALL be reported as p50, p95 and maximum in milliseconds with the host, the shell (headless harness and, for the UI, the browser) and the catalogue size. The verdict SHALL compare the p95 with the target of `targets.json` (placeholder 150 ms) and SHALL be PARTIAL, not MET, while change P22 has produced no reference-terminal measurement.

#### Scenario: Numbers present
- **WHEN** the report is written
- **THEN** it SHALL hold 1,000 samples counted, p50, p95, maximum, the target with status PLACEHOLDER and its source

#### Scenario: Not the reference terminal
- **WHEN** no P22 measurement exists
- **THEN** the verdict SHALL be `PARTIAL (browser or headless, placeholder target, reference terminal not measured, P22 gated)`

#### Scenario: P22 measurement exists
- **WHEN** the P22 report `criterion-8-reference-terminal` exists
- **THEN** the P-8 report SHALL cite its numbers and its verdict SHALL follow them, with the headless numbers marked as pre-measurement

### Requirement: P-9 Tenant isolation on the terminal and in the cloud
With two tenants seeded with at least 50 distinct marker strings each (product names, barcodes, store names, tenant id), a terminal enrolled in tenant A SHALL show no tenant B data: a byte scan of its SQLite file, WAL and logs SHALL find 0 of the B markers; requests with A's credentials for B's resources SHALL be refused; an upload naming B's tenant or store SHALL be rejected; and a session of the POS application role with tenant A set SHALL read 0 rows of B in every tenant table of `pos_sync` and `pos_branch`.

#### Scenario: Terminal storage
- **WHEN** the terminal of A has replicated and sold for the run
- **THEN** the byte scan for the 50 markers of B SHALL report 0 hits, and the same scan for 50 markers of A SHALL report at least 50 hits (positive control)

#### Scenario: Feed with the wrong tenant
- **WHEN** 10 feed requests with A's token ask for B's catalogue paths or a B store id
- **THEN** every one SHALL answer 403 or 404 and none SHALL contain a B marker

#### Scenario: Upload with a foreign store
- **WHEN** a batch from a terminal of A carries B's store id
- **THEN** the answer SHALL be 403 `STORE_MISMATCH` and nothing SHALL be stored

#### Scenario: Database level
- **WHEN** the harness connects as the application role with tenant A set and selects every tenant table
- **THEN** B rows SHALL be 0 in each table and the isolation harness of each service SHALL still pass

#### Scenario: Tenant from the token only
- **WHEN** a request body names tenant B and the token is A's
- **THEN** the stored tenant SHALL be A

### Requirement: P-10 Stale replica warning and block
A replica older than the configured maximum age SHALL show the stale warning and, when the tenant policy is set, SHALL block selling. The harness SHALL stop the real master feed and use a maximum age of 120 s in the run configuration.

#### Scenario: Below the limit
- **WHEN** the master has been unreachable for 119 s
- **THEN** no warning SHALL show and selling SHALL work

#### Scenario: Past the limit, warning only
- **WHEN** the age exceeds 120 s and the tenant policy "block" is off
- **THEN** the warning SHALL show and selling SHALL work

#### Scenario: Past the limit, blocked
- **WHEN** the age exceeds 120 s and the policy is on
- **THEN** selling SHALL be refused with the stale-replica reason of P03

#### Scenario: Recovery
- **WHEN** the master returns and the replica applies a page
- **THEN** the warning and the block SHALL clear within one poll interval, and the report SHALL print the observed time
