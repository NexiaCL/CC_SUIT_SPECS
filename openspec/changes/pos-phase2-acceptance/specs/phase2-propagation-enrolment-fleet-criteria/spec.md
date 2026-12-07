# Capability: phase2-propagation-enrolment-fleet-criteria

Phase 2 criteria 11 to 13 of `04-roadmap.md` section 6, named P-11 to P-13, and the propagation report. Measurement design in `design.md` D4 and D5.

## ADDED Requirements

### Requirement: P-11 Price propagation within 20 seconds, with a report
In a reference store with a branch server and 6 terminals, and in a store with no server and 6 terminals, a price saved in the master SHALL be applied by every online terminal within 20,000 ms, measured from the master commit of the price version (`committed_at` of the feed entry whose `seq` equals the `row_version`) to the commit of the terminal's local transaction that applied the page. The harness SHALL save 30 price changes per run, 10 s apart, each on a different product, in five runs: server with the hint channel up; server with it stopped; no server with its own socket up; no server with it stopped; and server with 1 of 6 terminals taken offline before the commit. Offline terminals SHALL be excluded and counted by reason. The report SHALL give, per run, the number in the population, the share within 20 s, p50, p95, maximum, every sample above 20 s by terminal and price version, and the excluded counts by reason.

#### Scenario: Server, hint up
- **WHEN** 30 changes are saved with 6 online terminals behind the branch server
- **THEN** 180 samples SHALL be `measured`, every lag SHALL be at most 20,000 ms for the verdict MET, and the report SHALL give share, p50, p95 and maximum

#### Scenario: No server, own socket
- **WHEN** the same run uses the store without a branch server
- **THEN** the same report SHALL be produced for 180 samples

#### Scenario: Hint stopped, poll interval derived
- **WHEN** the hint channel is stopped and 30 changes are saved
- **THEN** the report SHALL print the derived poll interval (P18) and the measured lags; if any exceeds 20,000 ms the verdict for that run SHALL be NOT MET and the shortfall SHALL be listed (OQ-23)

#### Scenario: One terminal offline
- **WHEN** 1 of 6 terminals is offline before each commit
- **THEN** 150 samples SHALL be `measured` and 30 SHALL be `excluded_offline`, the excluded count SHALL appear in the report, and the offline terminal SHALL catch up after reconnection with a lag that is not counted

#### Scenario: Two instruments agree
- **WHEN** the TENANT_ADMIN propagation report and the host-clock oracle are compared per sample
- **THEN** they SHALL agree within 1,000 ms for every sample, and any sample outside SHALL be listed and flagged (the verdict uses instrument B and states the flag)

#### Scenario: Samples are not dropped silently
- **WHEN** a sample is `excluded_clock`, `unavailable` or `excluded_not_enrolled`
- **THEN** it SHALL be counted under that reason, and the sum of all outcomes SHALL equal 30 times the number of enrolled terminals of the run

#### Scenario: Statement of limits
- **WHEN** the report is written
- **THEN** it SHALL state: one host, loopback network (latency is a lower bound), clock offset 0, the bound 3 of 180 (1.7%) at 95% confidence with zero misses, and that the percentile and production objective remain open (OQ-23)

### Requirement: P-12 Enrolment by PIN against the real registry and issuer
A PIN created in the TENANT_ADMIN registry SHALL enrol a terminal of the POS harness through the device credential exchange (E1) and the terminal SHALL then start without the PIN. A second use of the PIN, an expired PIN and a reissued old PIN SHALL be refused with the same status and the same response body. Repeated wrong PINs from one source SHALL lock that source at the limit configured in TENANT_ADMIN. After revoke or retire the credential exchange SHALL fail and the access token already issued SHALL stop working within its lifetime.

#### Scenario: Valid PIN
- **WHEN** a terminal enrols with a valid PIN
- **THEN** it SHALL receive a device credential bound to its key, the PIN SHALL be spent (the registry shows the terminal `enrolled` and no PIN lookup row remains), and a heartbeat with the token SHALL be accepted by the K9 ingest

#### Scenario: Start without the PIN
- **WHEN** the terminal process is restarted with no PIN available
- **THEN** it SHALL obtain a device access token with its credential and key proof, pull K4 and send a heartbeat

#### Scenario: Three refusals look the same
- **WHEN** the PIN is used a second time, an expired PIN is used, and an old PIN is used after a reissue
- **THEN** the three answers SHALL have the same status and byte-identical bodies (correlation id header excluded), and each refusal SHALL take at least `ENROL_REFUSAL_MIN_MS` of the TENANT_ADMIN configuration

#### Scenario: Source locked
- **WHEN** the number of wrong PINs from one source reaches the configured limit (read from the TENANT_ADMIN configuration)
- **THEN** the next attempt from that source, even with a valid PIN, SHALL answer 429, and a second source SHALL not be affected

#### Scenario: Revocation bound measured
- **WHEN** a terminal is retired in the registry while it holds a valid access token and the token lifetime is configured to 20 s for the run
- **THEN** a new token exchange SHALL fail immediately, the old token SHALL be accepted by K4 until its expiry and refused after it, and the report SHALL print the measured bound next to the configured lifetime (risk R-6)

#### Scenario: Wrong store
- **WHEN** a PIN of store S1 is presented by a branch server that sends `expected_store_id` of S2
- **THEN** the exchange SHALL be refused with the same uniform answer

#### Scenario: No PIN in logs
- **WHEN** the logs of the five services and the harness are scanned for the PINs issued during the run
- **THEN** 0 hits

### Requirement: P-13 Fleet dashboard against real nodes
With the real gateway, branch server and terminals sending K9 heartbeats, the TENANT_ADMIN fleet suite of P21 SHALL pass against the stack: each store shows green, amber or red by the rule of `pos-tenant-admin-fleet-dashboard` D5, its terminals appear under it with price version behind and signing level, a node that stops turns offline after the tenant's N seconds, and the page shows a loading state, a visible error with retry and disabled buttons during requests.

#### Scenario: Green store
- **WHEN** all nodes of a store are online, caught up, level N0, queues young
- **THEN** the store SHALL be green with no reasons

#### Scenario: Silent terminal
- **WHEN** one terminal is stopped
- **THEN** after N seconds plus one heartbeat interval (both read from the tenant setting) the store SHALL be amber with reason `NODE_OFFLINE` and the terminal SHALL show offline

#### Scenario: Store dark
- **WHEN** every node of a store is stopped
- **THEN** the store SHALL be red with reason `STORE_DARK`

#### Scenario: Price behind
- **WHEN** one terminal is blocked from applying the feed for longer than `behindGraceSeconds` after a commit
- **THEN** the store SHALL be amber with `PRICE_BEHIND` and the page SHALL show the number of feed entries behind for that terminal

#### Scenario: Signing level N1
- **WHEN** a terminal reports N1 (local instance unreachable, cloud signing)
- **THEN** the store SHALL be amber with `SIGNING_N1`; and no heartbeat of the whole run SHALL carry `N2`

#### Scenario: UI states
- **WHEN** the API is slowed, then stopped
- **THEN** the page SHALL show a loading state, then a visible error with a retry action, buttons SHALL be disabled during a request, and retry SHALL succeed after the API returns

#### Scenario: Suite counts
- **WHEN** the P21 suite runs with trace and screenshots off
- **THEN** the report SHALL print the number of specs passed and failed and the Playwright version; any failure SHALL be a finding against P21 or P16 to P18
