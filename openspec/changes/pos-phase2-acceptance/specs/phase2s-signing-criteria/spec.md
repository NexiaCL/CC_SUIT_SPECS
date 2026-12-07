# Capability: phase2s-signing-criteria

Phase 2S criteria 1 to 10 of `04-roadmap.md` section 7, named S-1 to S-10, with the folio duplication property (risk R-1) and the in-doubt fault matrix (risk R-2) run end to end. Everything runs in certification mode with test certificates and a bridge double; Chile tax, folio and annulment behaviour stays UNCONFIRMED (OQ-2, OQ-3, OQ-4, OQ-17) and each report says so. Run recipes in `design.md` D7.

## ADDED Requirements

### Requirement: S-1 Uniqueness over 50,000 requests, and the property test
50,000 signing requests from 24 concurrent terminal clients SHALL be spread as 20,000 through the local instance and 10,000 through the cloud instance while both are up, then 10,000 through the promoted standby and 10,000 through the cloud instance. At least 2 document types SHALL be used with at least 1,000 requests of the second. No (legal entity, document type, number) SHALL appear twice and every number SHALL lie inside the lease of the instance that issued it. The run SHALL be capped at 60 minutes. A deliberately overlapping lease configuration SHALL make the same checks fail.

#### Scenario: No duplicates and all inside the lease
- **WHEN** the 50,000 requests complete
- **THEN** the oracle SHALL find 50,000 distinct (legal entity, document type, number) triples, 0 numbers outside the lease of the issuing instance, and the report SHALL print the counts per instance, per document type, the duration, the throughput, and p50, p95 and maximum latency per instance kind against the placeholders (500 ms local, 1,500 ms cloud)

#### Scenario: Overlap is detected
- **WHEN** the run is repeated at small scale (2,000 requests) with the lease of the standby overlapping the local lease by 10 numbers
- **THEN** the checks SHALL report the duplicates or the ledger SHALL refuse the lease, and the mutation verdict SHALL be detected

#### Scenario: Promotion uses its own range
- **WHEN** the standby is promoted
- **THEN** every number it issues SHALL be inside its own sub-range and outside every range of the primary

#### Scenario: Time cap
- **WHEN** 60 minutes pass before 50,000 requests are done
- **THEN** the run SHALL stop, the report SHALL give the count done, and the verdict SHALL be NOT MET (the numbers are not extrapolated)

#### Scenario: Property test on generated leases
- **WHEN** the property generator produces 1,000 seeded sets of 2 to 6 instances with non-overlapping ranges and issues numbers in random interleavings against the real ledger
- **THEN** duplicates SHALL be 0, and for 100 sets that overlap by at least 1 number every set SHALL be flagged

#### Scenario: Ledger constraints
- **WHEN** a number outside the lease range is inserted, and a second row with an existing (legal entity, document type, number) is inserted
- **THEN** the database SHALL refuse both

#### Scenario: Restore does not repeat numbers
- **WHEN** an instance database is restored from a dump taken 1,000 numbers earlier
- **THEN** the instance SHALL refuse to sign until the lease is renewed, and after renewal no number issued before the restore SHALL be issued again

#### Scenario: Statement of the bound
- **WHEN** the report is written with 0 duplicates
- **THEN** it SHALL state the bound 0.006% per request at 95% confidence (3 of 50,000)

### Requirement: S-2 Counter durability under 100 kills
The instance process SHALL be killed with `SIGKILL` at 100 seeded instants during signing and restarted, and after each kill the counter, the last signed document and the last outbox row SHALL agree (all present or all absent, one transaction). At least 10 kills SHALL land inside the transaction between the counter step and the commit, by the test-only phase trace; otherwise the run SHALL be repeated up to 3 times with shifted seeds and then reported NOT CONCLUSIVE (counted as NOT MET).

#### Scenario: Invariant after each kill
- **WHEN** a kill has landed and the instance has restarted
- **THEN** the highest issued number SHALL appear in the counter, the document table and the outbox table together, or in none of them, and no number below it SHALL be missing from the document table without a recorded void

#### Scenario: Coverage of phases
- **WHEN** the 100 kills are classified by the phase trace
- **THEN** the report SHALL print the count per phase and at least 10 SHALL be in the commit window

#### Scenario: A split write is caught
- **WHEN** the control instance writes the counter and the document in two transactions
- **THEN** at least one kill SHALL produce a violation and the check SHALL detect it

#### Scenario: Statement of the bound
- **WHEN** 0 violations are found
- **THEN** the report SHALL state the bound 3% per kill at 95% confidence

### Requirement: S-3 Terminals hold no key
After a signing run, a scan of the terminal's storage (SQLite files, WAL, logs, caches), of its heap snapshot and of its outbound traffic log SHALL find no key material: no PEM header, no `<RSASK>` or CAF marker, none of the base64 or DER bytes of the test certificate's private key (known to the test because it generated it), no PKCS#12 magic. Terminals SHALL reach the signer only through the instance API.

#### Scenario: Clean terminal
- **WHEN** 200 documents have been signed through the instance by one terminal and the scans run
- **THEN** the scans SHALL report 0 hits in storage and 0 in the heap snapshot

#### Scenario: The scan can find a key (positive control)
- **WHEN** the test key bytes are planted in a control file and in the memory of a control process
- **THEN** the scans SHALL report at least 1 hit in each

#### Scenario: Only instance API calls
- **WHEN** the traffic log of the terminal is listed
- **THEN** every call SHALL go to a sync, K4, K9 or `/fiscal/v1/` path of an instance or service of the stack and none to the bridge double or any other host

#### Scenario: Dependency guard
- **WHEN** `npm run check:no-key-deps` runs in POS and MFL
- **THEN** both SHALL exit 0

### Requirement: S-4 Failover and the in-doubt fault matrix
With the local instance stopped, the cloud instance SHALL sign: over 1,000 requests the p95 latency SHALL be reported against the cloud placeholder (1,500 ms) and the time from the last local success to the first cloud success SHALL be reported. A promoted standby SHALL use only its own range. The in-doubt matrix SHALL run 6 variants of 20 repetitions: (1) the primary commits and the response is dropped, (2) the primary is slower than the terminal timeout and the terminal resends elsewhere, (3) the standby is promoted while lagging behind the primary, (4) the registry is unreachable with the tenant fail-closed option off, (5) the same with the option on, (6) the response is dropped twice in a row. Each run SHALL end with exactly one active document per sale key.

#### Scenario: Cloud signs when local is down
- **WHEN** the local instance is stopped and 1,000 requests are sent
- **THEN** every request SHALL end in a signed document from the cloud instance, 0 requests SHALL be refused for a missing instance, and the p95 latency SHALL be printed with the placeholder label

#### Scenario: Dropped response after commit
- **WHEN** the response of a committed signing is dropped and the terminal resends the same sale key to another instance
- **THEN** exactly one active document SHALL exist for the sale key, a pair or annulment record SHALL exist if a second document was issued, and the terminal SHALL show a document whose number is in the ledger as active

#### Scenario: Same key on the same instance
- **WHEN** the same sale-derived key is sent twice to one instance
- **THEN** the second answer SHALL return the same document and the same number, and the counter SHALL not move

#### Scenario: Slow primary
- **WHEN** the primary answers after the terminal has resent elsewhere
- **THEN** the late answer SHALL be ignored by the terminal and one active document SHALL remain

#### Scenario: Lagging promoted standby
- **WHEN** the standby is promoted without the last document of the primary
- **THEN** the registry SHALL detect the pair for the sale key and exactly one of the two SHALL remain active after the correction policy runs

#### Scenario: Registry unreachable, fail-closed off
- **WHEN** the registry is stopped and the option is off
- **THEN** the signing SHALL proceed and the document SHALL carry the "unchecked in doubt" mark, and after the registry returns the mark SHALL be resolved to one active document

#### Scenario: Registry unreachable, fail-closed on
- **WHEN** the same happens with the option on
- **THEN** the sale SHALL be held and no document SHALL be issued until the registry returns

#### Scenario: Matrix totals
- **WHEN** the matrix finishes
- **THEN** the report SHALL show 6 variants of 20 runs (120), the count of runs with exactly one active document per sale key (expected 120), and the statement that the faults are deterministic so the repetitions vary timing only and no rate is claimed

### Requirement: S-5 Annulment of a duplicate
A duplicate document detected after failover SHALL be annulled by the path that the Chile correction policy data selects (AN-1 or AN-2). The sale SHALL keep one active document. The legal form of the correction is UNCONFIRMED until OQ-17 is answered.

#### Scenario: Duplicate annulled
- **WHEN** the lagging-standby run produces two documents for one sale key
- **THEN** one SHALL be annulled through the selected path, the annulment SHALL be dispatched to the bridge double once, and the sale SHALL have exactly one active document

#### Scenario: Policy data changes the path
- **WHEN** the correction policy data selects the other path
- **THEN** the same run SHALL use that path with no code change

#### Scenario: Statement
- **WHEN** the report is written
- **THEN** it SHALL state that the legal form of the correction is UNCONFIRMED (OQ-17) and that the run proves the mechanism only

### Requirement: S-6 Outbox to the bridge
A signed document SHALL reach the bridge double once. A duplicate-number answer from the double SHALL be recorded and alerted. The age of the oldest unsent document SHALL be reported.

#### Scenario: Once per correlation id
- **WHEN** 1,000 documents are dispatched, with the response of 50 dropped so that the outbox retries
- **THEN** the double SHALL hold each correlation id exactly once as processed and 0 documents SHALL be lost

#### Scenario: Duplicate number answer
- **WHEN** the double answers `DUPLICATE_FOLIO` for a second claim of a number under a new correlation id
- **THEN** the outbox SHALL record it, an alert SHALL exist, and the document SHALL not be dispatched again

#### Scenario: Oldest unsent age
- **WHEN** the double is stopped for 120 s while documents keep being signed and then restarted
- **THEN** the reported oldest-unsent age SHALL grow to within 5 s of 120 s and fall to 0 within 60 s after the restart

### Requirement: S-7 No instance reachable means no document, and no N2
With the local instance, the standby and the cloud instance all unreachable, no document SHALL be issued and the sale SHALL be blocked; the cart SHALL be suspendable and completable when an instance returns. No code path SHALL emit signing level N2.

#### Scenario: All unreachable
- **WHEN** the three are stopped and a sale is completed at the terminal
- **THEN** no document SHALL be issued, the sale SHALL be blocked with the P25 reason, and the signing level shown SHALL not be N2

#### Scenario: Suspend and resume
- **WHEN** the cart is suspended, an instance is restarted, and the cart is recalled and completed
- **THEN** one document SHALL be issued and the sale SHALL complete once

#### Scenario: No N2 anywhere
- **WHEN** all K9 heartbeats of the whole acceptance run are collected, and the source of POS and MFL is searched for the literal `N2` outside tests
- **THEN** the set of `signingLevel` values SHALL be a subset of {N0, N1}, and the only source match SHALL be the K9 schema enum of the vendored contract

### Requirement: S-8 Port conformance on every target
The 63-case port conformance suite SHALL run on the test signer in process, the test signer over HTTP, the MFL local instance over HTTP and the MFL cloud instance over HTTP. All SHALL use the same case ids.

#### Scenario: Same case list
- **WHEN** `listCases()` is hashed in POS (vendored) and in MFL
- **THEN** the two hashes SHALL be equal and the count SHALL be 63

#### Scenario: Results per target
- **WHEN** the suites finish
- **THEN** the test signer in process SHALL pass 60 cases with FP-X03, FP-X04 and FP-X06 skipped for the missing `http-binding`; the test signer over HTTP SHALL pass 63; each real instance SHALL pass every case its declared capabilities require, with the skipped cases listed and each skip explained by a missing capability

#### Scenario: Required case skipped
- **WHEN** a target omits a capability that the suite requires of it
- **THEN** the registration SHALL fail and the verdict SHALL be NOT MET

### Requirement: S-9 Numbering administration
An authorization nearing expiry SHALL raise an alert. Used and voided numbers SHALL be listable by range. A lease lost to a connectivity gap SHALL be recovered without reusing a number.

#### Scenario: Expiry alert
- **WHEN** a test numbering authorization expires within the alert threshold configured in M04
- **THEN** an alert SHALL exist before the threshold is reached again and SHALL clear after a new authorization is imported

#### Scenario: Ranges
- **WHEN** 500 numbers are issued and 20 are voided
- **THEN** listing by range SHALL return the used set and the voided set equal to the oracle's sets (500 and 20)

#### Scenario: Lease gap
- **WHEN** an instance loses its link to fiscal-config for longer than its lease, then regains it
- **THEN** it SHALL refuse to sign after the lease ends (`LEASE_EXPIRED`), receive a new lease from the unused part, and the new numbers SHALL be disjoint from every earlier one

### Requirement: S-10 Signature profile and no production issuance
Signed documents SHALL verify against the test vectors extracted from the bridge signing code. A request in the production environment SHALL be refused by the environment guard.

#### Scenario: Vectors
- **WHEN** `check-bridge-parity.sh` (M01) runs and 200 documents sampled with a fixed seed from S-1 are verified with the bridge verification code (read-only reference)
- **THEN** the parity script SHALL exit 0 and 200 of 200 documents SHALL verify

#### Scenario: Statement
- **WHEN** the report is written
- **THEN** it SHALL state that the regulator rule on the algorithm remains UNCONFIRMED and that the result proves parity with the bridge code only

#### Scenario: Production refused
- **WHEN** one signing request with environment `production` is sent to each instance kind
- **THEN** each SHALL be refused and no number SHALL be consumed
