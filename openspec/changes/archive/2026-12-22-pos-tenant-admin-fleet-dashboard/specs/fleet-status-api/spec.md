# Capability: fleet-status-api

Example fleet: tenant `T-A`, stores `S01` to `S04`, each with 6 enrolled terminals (24 terminals), stores
`S01` to `S03` with a branch server (the reference sizing, used as an example only). Example parameters: N 30,
behind grace 30 seconds, queue age threshold 300 seconds, clock offset threshold 60,000 ms. All thresholds
are proposals [U] and per-tenant settings.

## ADDED Requirements

### Requirement: Store status rule
The API SHALL return for each store a status of `green`, `amber`, `red` or `grey` and the list of every
reason that applies, by this rule, first match wins: `grey` when the store expects no node; `red` when no
expected node is online or any online node reports `N2`; `amber` when not red and any of: an expected
node is offline, an online node reports `N1`, an online node is behind, an online node has an oldest
queue age above the threshold, an online node has a clock offset above the threshold, an online node
reports a state other than `S0` or `S4`; otherwise `green`.

#### Scenario: All healthy is green
- **WHEN** all 7 expected nodes of `S01` are online, `S0`, `N0`, at the head, queues young, offsets small
- **THEN** the status SHALL be `green` with no reasons

#### Scenario: One terminal offline is amber
- **WHEN** terminal `T-03` of `S01` has been silent for 31 seconds and the others are healthy
- **THEN** the status SHALL be `amber` with reason `NODE_OFFLINE`

#### Scenario: Store dark is red
- **WHEN** all 7 nodes of `S01` are silent beyond N
- **THEN** the status SHALL be `red` with reason `STORE_DARK`

#### Scenario: N2 is red
- **WHEN** terminal `T-02` is online and reports `N2` and the rest are healthy
- **THEN** the status SHALL be `red` with reason `SIGNING_N2`

#### Scenario: N1 is amber
- **WHEN** an online terminal reports `N1`
- **THEN** the status SHALL be `amber` with reason `SIGNING_N1`

#### Scenario: Branch server down while terminals reach the cloud
- **WHEN** `B-01` is offline and terminals report `S2` over HTTP
- **THEN** the status SHALL be `amber` with reasons `NODE_OFFLINE` and `CONNECTIVITY_DEGRADED`

#### Scenario: Store with no server
- **WHEN** store `S04` has no branch server and its 6 terminals report `S4` and are healthy
- **THEN** the status SHALL be `green`

#### Scenario: Price behind
- **WHEN** the store head is seq 124 committed 31 seconds ago and terminal `T-05` reports cursor 122
- **THEN** the status SHALL be `amber` with reason `PRICE_BEHIND` and `T-05` shows `seq_behind` 2

#### Scenario: Head too young to be late
- **WHEN** the head is seq 124 committed 10 seconds ago and a terminal reports cursor 123
- **THEN** the terminal SHALL not be behind and the status SHALL be `green`

#### Scenario: Old queue and clock drift
- **WHEN** an online node has an oldest queue age of 301 seconds, and another has a clock offset of 60,001 ms
- **THEN** the status SHALL be `amber` with reasons `QUEUE_OLD` and `CLOCK_DRIFT`

#### Scenario: Several reasons are all listed
- **WHEN** one terminal is offline and another reports `N1`
- **THEN** the reasons SHALL list `NODE_OFFLINE` and `SIGNING_N1`

#### Scenario: Not enrolled terminals do not count
- **WHEN** a store has 2 enrolled and healthy terminals and 4 in `pending_enrolment`
- **THEN** the status SHALL be `green` and the 4 SHALL be listed as not enrolled

#### Scenario: Nothing expected is grey
- **WHEN** a new store has no terminal and no branch server
- **THEN** the status SHALL be `grey` with reason `NO_NODES`

#### Scenario: Thresholds per tenant
- **WHEN** tenant `T-A` sets the queue age threshold to 600
- **THEN** a queue age of 301 SHALL not raise `QUEUE_OLD` for `T-A`, and SHALL for a tenant on the default

### Requirement: Stores list
`GET /v1/fleet/stores` SHALL return the stores of the token's tenant with status, reasons, node counts,
the worst signing level, the largest `seq_behind`, the last seen time and `as_of`, in cursor pages by store
code with an optional status filter.

#### Scenario: The reference fleet
- **WHEN** one store is green, one amber, one red and one grey and a user lists the stores
- **THEN** the response SHALL be 200 with the four stores ordered by code, each with its status and counts of expected, online and offline nodes

#### Scenario: Filter
- **WHEN** the list is filtered with `status=red`
- **THEN** only red stores SHALL be returned

#### Scenario: Closed store
- **WHEN** a store is `closed`
- **THEN** it SHALL be listed with status `grey` and a flag `closed`

#### Scenario: Pagination
- **WHEN** a tenant has 120 stores and the page size is 100
- **THEN** the first page SHALL hold 100 and a cursor SHALL lead to the other 20

#### Scenario: Head from the cache when the master is down
- **WHEN** the master port fails and a cached head exists
- **THEN** the response SHALL be 200, use the cached head and carry `head_stale` true with its age

#### Scenario: No head at all
- **WHEN** the master port fails and no head was ever stored
- **THEN** the response SHALL be 200, behind SHALL not be evaluated and each store SHALL carry the note `HEAD_UNKNOWN`

### Requirement: Store detail with terminals underneath
`GET /v1/fleet/stores/{storeId}` SHALL return the store summary, its branch server when known and its
terminals with liveness, last seen, connectivity state, signing level, feed cursor, versions behind, queue
depth and age, package version, clock offset and flaps in the last hour.

#### Scenario: Terminals under the store
- **WHEN** a user reads `S01`
- **THEN** the response SHALL list `B-01` and the 6 terminals ordered by code, each with the fields above and `registry_status`

#### Scenario: Never seen terminal
- **WHEN** an enrolled terminal has sent nothing
- **THEN** it SHALL be listed with liveness `never_seen`, null last seen and no state fields

#### Scenario: Another tenant's store
- **WHEN** a user of `T-A` reads a store id of `T-B`
- **THEN** the response SHALL be 404 identical to an unknown id

#### Scenario: No secret and no sale data
- **WHEN** any fleet response is scanned
- **THEN** it SHALL contain no PIN, no credential, no price, no sale and no personal data

### Requirement: History of a node
`GET /v1/fleet/stores/{storeId}/nodes/{nodeId}/history?window=` SHALL return the liveness transitions in
the window, the open offline period if any, and the flap count.

#### Scenario: History with an open period
- **WHEN** a node went offline at 40, returned at 70, was last heard at 100, and the history is read at 200
- **THEN** the response SHALL list two transitions and an open offline period since 130, and a flap count of 2

#### Scenario: Window bound
- **WHEN** the window is above the history retention
- **THEN** the response SHALL be 422 `VALIDATION_FAILED`

### Requirement: Authorization per tenant
Fleet reads SHALL need any authenticated user of the tenant from the verified K2 token, settings writes
SHALL need role `tenant_admin`, and the tenant SHALL come only from the token.

#### Scenario: No token
- **WHEN** a fleet route is called with no token
- **THEN** the response SHALL be 401

#### Scenario: Tenant in the query
- **WHEN** a query has `tenant_id` of `T-B` with a `T-A` token
- **THEN** it SHALL be rejected or ignored, and no data of `T-B` SHALL be returned

#### Scenario: Staff token
- **WHEN** a platform staff token is used
- **THEN** the response SHALL be 401

#### Scenario: Simulated reference fleet end to end
- **WHEN** the simulator runs the example fleet for 5 simulated minutes in a variant where `S01` has one terminal silent, `S02` has one terminal at `N1`, `S03` is dark, and `S04` has no terminals
- **THEN** the API SHALL show them as amber, amber, red and grey with the expected reasons

## ADDED Requirements

### Requirement: HTTP client of the master feed head
The unit SHALL read the feed head and commit times of the master through an HTTP adapter of `MasterFeedHead`, with the service key header, an https base URL, a timeout and a response size cap.

#### Scenario: Head of a store
- **WHEN** the master answers `{ "latestSeq": 42, "committedAt": "2026-12-03T10:00:00.000Z" }` for the head route
- **THEN** `getHead` SHALL return `latestSeq` 42 and `committedAtMs` of that time, and the request SHALL carry `X-Service-Key`

#### Scenario: No entry
- **WHEN** the master answers 404, or `committedAt` is null
- **THEN** `getHead` SHALL return `null`

#### Scenario: Commit time of an entry
- **WHEN** the master answers `{ "seq": 7, "committedAt": "..." }`, or 404 `SEQ_NOT_FOUND`
- **THEN** `getCommitTime` SHALL return the time in ms, or `null`

#### Scenario: Master unavailable or hostile
- **WHEN** the master answers 500, a redirect, an invalid body, a body above the cap, or does not answer within the timeout
- **THEN** the call SHALL reject without leaking the key, and an `http` URL outside local SHALL be refused at configuration
