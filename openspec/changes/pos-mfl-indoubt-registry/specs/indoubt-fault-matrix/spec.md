# Capability: indoubt-fault-matrix

`services/outbox/tests/fault-matrix/`. Detail in `design.md` D8. Risk R-2 guard. The terminal-side twin is P25. Instances are the real engine with in-memory stores; the registry and outbox are the real service on PostgreSQL; the bridge is the fake of M09.

## ADDED Requirements

### Requirement: Each case of doc 3 section 7.6.1 ends with exactly one active document per sale key
For the eight scenarios S1 to S8 of `design.md` D8, after resolution, exactly one non-annulled document SHALL exist per signing key, every pair SHALL be resolved or `follow_up_pending`, and no two documents SHALL share a fiscal number.

#### Scenario: S1 request never reached the primary
- **WHEN** the primary receives nothing and the terminal resends to the cloud
- **THEN** one document SHALL exist and no pair

#### Scenario: S2 response lost, registry published
- **WHEN** the primary commits and publishes, then loses the response
- **THEN** the cloud SHALL answer `KEY_SIGNED_ELSEWHERE`, the terminal SHALL fetch the primary's document by key, and one document and no pair SHALL result

#### Scenario: S3 response lost, publish lost
- **WHEN** the primary commits but its publish never arrives, and the cloud signs `unchecked`
- **THEN** both documents SHALL relay and be held as a pair, AN-1 SHALL leave one active and one annulled, and the annulled number SHALL appear once as a `NumberSkipped` event in the ledger event queue

#### Scenario: S4 primary crashed before commit
- **WHEN** the primary stored nothing
- **THEN** one document SHALL exist (cloud) and no pair

#### Scenario: S5 slow primary
- **WHEN** the primary commits after the terminal resent
- **THEN** the end state SHALL equal S3 for 20 timing seeds

#### Scenario: S6 lagging promoted standby
- **WHEN** a standby with its own sub-range lacks the primary's key and signs
- **THEN** the numbers of the two documents SHALL be in disjoint ranges (A in 1 to 10,000, B in 10,001 to 20,000), a pair SHALL be detected and AN-1 SHALL resolve it

#### Scenario: S7 fail-closed
- **WHEN** the registry is down, `inDoubt` is true and fail-closed is configured
- **THEN** the cloud SHALL answer `REGISTRY_UNREACHABLE`, no number SHALL be consumed and no document SHALL exist for the resend

#### Scenario: S8 both submitted
- **WHEN** hold window 0 and a late registry let both documents be submitted before the pair is found
- **THEN** AN-1 SHALL be refused with `DOCUMENT_ALREADY_SUBMITTED`, AN-2 SHALL give `follow_up_pending` and the closing note SHALL resolve it

### Requirement: Nothing unsafe reaches the bridge
In every scenario the fake bridge SHALL receive no dispatch for an annulled document or for a document held by an open pair, and no document SHALL be dispatched twice.

#### Scenario: Bridge ledger
- **WHEN** the 46 runs complete
- **THEN** the fake bridge's claim ledger SHALL show at most one claim per correlation id and zero claims for annulled or held documents

### Requirement: The matrix has teeth
Removing the pair guard, the registry check or the hold SHALL make at least one scenario fail.

#### Scenario: Mutants
- **WHEN** three mutants run (pair guard removed, cloud registry check disabled, hold window forced to 0 with pair detection only at dispatch)
- **THEN** S5, S2 and S3 SHALL fail respectively

### Requirement: Terminal twin contract
The matrix SHALL document, in `tests/fault-matrix/README.md`, which behaviours of the scripted terminal are the assumptions P25 must satisfy (bounded wait, query order, `inDoubt` flag only on the resend to another instance).

#### Scenario: Assumptions listed
- **WHEN** the README is read by the P25 builder
- **THEN** it SHALL list each rule of doc 3 section 7.6.3 layers 2, 7 used by the scripted terminal with the scenario that depends on it
