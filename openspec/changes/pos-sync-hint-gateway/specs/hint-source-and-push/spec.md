# Capability: hint-source-and-push

The poller that learns the head of each connected store and the push of K9 hints. Design D4. The master is a fake HTTP server serving `{latestSeq, committedAt}`; time and the sender are injected; the lease is exercised against PostgreSQL.

## ADDED Requirements

### Requirement: Leader election by lease
Exactly one poller loop SHALL tick at a time. `hintPoller` SHALL take the lease `hint-poller` with a TTL of 5 s and renew it each tick; an invocation that finds the lease held SHALL retry every 200 ms for up to 5 s and exit when it cannot take it. An invocation SHALL stop 62 s after it started and release the lease.

#### Scenario: Handover without a gap
- **WHEN** invocation A runs from t=0 to t=62 s and invocation B starts at t=60 s
- **THEN** B SHALL take the lease within 200 ms after A releases it at t=62 s, and ticks SHALL occur every 1,000 ms (plus or minus 100 ms) without a missing second

#### Scenario: Crash of the leader
- **WHEN** A renews for the last time at t=10 s and then stops without releasing, and B starts at t=11 s
- **THEN** B SHALL take the lease at t=15 s (the TTL of 5 s after the last renewal) within 200 ms, which is inside its 5 s wait

#### Scenario: Two pollers never tick together
- **WHEN** two invocations run concurrently for 10 simulated seconds
- **THEN** each second SHALL have ticks from exactly one holder

### Requirement: Head polling
Each tick SHALL read the head of every store returned by `gateway_open_stores` with at most 20 requests in flight, a timeout of 800 ms and the header `x-service-key`. The open-store list SHALL be refreshed every 5 ticks. A store without an open connection SHALL not be polled.

#### Scenario: Only connected stores
- **WHEN** 3 stores have open connections and a fourth had its last connection closed
- **THEN** the master SHALL receive 3 head requests per tick after the refresh

#### Scenario: Concurrency cap
- **WHEN** 50 stores are open and each head answer takes 100 ms
- **THEN** no more than 20 requests SHALL be in flight and the tick SHALL end within 300 ms

#### Scenario: Service key is sent and not logged
- **WHEN** a tick runs
- **THEN** every head request SHALL carry `x-service-key` and the key text SHALL appear 0 times in the log

### Requirement: Hint is sent when the sequence rises
When `latestSeq` is above the stored `last_hint_seq` of the store the gateway SHALL build the hint with the vendored `buildHint` (type `hint`, `schemaVersion` 1, `feed` `k4`, tenant, store, `latestSeq`, `sentAt`), verify it with `checkHintSize` (at most 512 bytes), send it to every `OPEN` connection of the store with at most 10 concurrent sends, and then raise `last_hint_seq`. It SHALL send nothing when the sequence is equal or lower. A hint SHALL contain no field other than those of the schema.

#### Scenario: Golden hint
- **WHEN** the head moves from 123 to 124 for store `3c9d0e1a-6f2b-4a85-9d41-000000000001`
- **THEN** every connection of that store SHALL receive a frame that validates against `hint.v1.schema.json` and equals the example `hint.json` except `sentAt`, with `latestSeq` 124

#### Scenario: No change, no hint
- **WHEN** the head stays at 124 for 10 ticks
- **THEN** 0 hints SHALL be sent after the first

#### Scenario: Burst of changes
- **WHEN** the head moves 124, 125, 126 between two ticks
- **THEN** one hint with `latestSeq` 126 SHALL be sent

#### Scenario: Lower value ignored
- **WHEN** the head answers 120 while `last_hint_seq` is 124
- **THEN** no hint SHALL be sent and `last_hint_seq` SHALL stay 124

#### Scenario: Branch server and terminals both connected
- **WHEN** a store has a branch-server connection and two terminal connections
- **THEN** all 3 SHALL receive the hint

#### Scenario: Other store and other tenant
- **WHEN** a hint is sent for tenant A store S1
- **THEN** connections of S2 of tenant A and of S1 of tenant B (same store id value) SHALL receive nothing

#### Scenario: Gateway time for a store of 6 connections
- **WHEN** 6 connections each have a sender with 100 ms latency
- **THEN** all sends SHALL complete within 200 ms of the head answer (10 concurrent sends)

### Requirement: Failures are quiet and bounded
A head request that fails or times out SHALL skip that store for the tick. After 5 consecutive ticks in which every head request failed the gateway SHALL log `hint_source_down` once, and `hint_source_up` at the next success. A 410 from the sender SHALL delete the connection row. A send error other than 410 SHALL be logged by connection id without the frame and SHALL not stop the other sends.

#### Scenario: Master down
- **WHEN** the master does not answer for 7 ticks and then recovers
- **THEN** one `hint_source_down` line SHALL be logged at tick 5 and one `hint_source_up` line at the first success, and the hint for the sequence that rose meanwhile SHALL be sent at that tick

#### Scenario: Gone connection
- **WHEN** the sender answers 410 for one of 3 connections
- **THEN** its row SHALL be deleted and the other 2 SHALL receive the hint

#### Scenario: One send fails
- **WHEN** one send throws a network error
- **THEN** the other sends SHALL complete and the failure SHALL be logged without the frame text

### Requirement: Sweep expired connections
Every 5 ticks the poller SHALL close the connections returned by `gateway_expired_connections` as in `gateway-connections`.

#### Scenario: Sweep cadence
- **WHEN** a token expires at tick 7
- **THEN** the connection SHALL be closed at tick 10 at the latest
