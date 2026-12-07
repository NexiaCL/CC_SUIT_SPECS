# Capability: numbering-core

`packages/numbering/` of `../CC_SUIT_MFL` (pure, no IO, no clock, no store). Detail in `design.md` D1. Risk R-1 guard (a).

## ADDED Requirements

### Requirement: Range arithmetic and first-fit allocation
The package SHALL export `FolioRange`, `size`, `subtract`, `allocate` and `overlaps`. `allocate(free, wanted)` SHALL return the lowest range of exactly `wanted` contiguous numbers inside one free range, or `null`.

#### Scenario: First fit
- **WHEN** `free` is `[1..100]`, `[200..400]` and `wanted` is 150
- **THEN** `allocate` SHALL return `[200..349]`

#### Scenario: Subtract and merge
- **WHEN** `subtract([1..1000], [[10..20],[15..30],[500..500]])` is evaluated
- **THEN** the result SHALL be `[1..9]`, `[31..499]`, `[501..1000]` sorted and merged, and its sizes SHALL sum to 1000 - 21 - 1 = 978

#### Scenario: Not enough room
- **WHEN** `wanted` exceeds every free range
- **THEN** `allocate` SHALL return `null`

### Requirement: Lease and ledger state machines
`nextLeaseState` and `nextLedgerState` SHALL implement the moves of `design.md` D1 and return `illegal` for every other pair.

#### Scenario: Lease table
- **WHEN** the test evaluates 5 states x 4 events
- **THEN** exactly the moves of the table SHALL be legal and `returned` and `revoked` SHALL accept no event

#### Scenario: Ledger table
- **WHEN** the test evaluates 8 states (7 plus `available`) x the ledger events
- **THEN** `accepted`, `rejected` and `annulled` SHALL accept no event and `annulled` SHALL be reachable only from `available`, `skipped` and `orphan`

### Requirement: No duplicate across any set of non-overlapping leases
For any set of leases produced by `allocate` and the operations grant, return, revoke, expire and annul, the invariants I1 to I4 of `design.md` D1 SHALL hold after every operation. A deliberately overlapping set SHALL fail the property test.

#### Scenario: Property run
- **WHEN** 1,000 seeded scenarios (1 to 3 CAF ranges of 1 to 100,000 numbers, up to 200 operations each) run
- **THEN** I1 (held ranges disjoint), I2 (inside a CAF), I3 (available + held + annulled = total) and I4 (one ledger state per number) SHALL hold after each operation

#### Scenario: Mutation case
- **WHEN** the mutant allocator that overlaps the previous range by one number is substituted
- **THEN** at least one scenario SHALL fail and the test SHALL assert that failure

#### Scenario: Reproducible seeds
- **WHEN** the run is repeated with the same seeds
- **THEN** the sequence of operations and the final states SHALL be equal

### Requirement: Gaps
`gapsOf(first, lastUsed, seen)` SHALL return the numbers of `[first, lastUsed]` not in `seen`, ascending.

#### Scenario: Crash gap
- **WHEN** `first` is 100, `lastUsed` 109 and `seen` holds all but 103 and 107
- **THEN** the result SHALL be `[103, 107]`

#### Scenario: Nothing used
- **WHEN** `lastUsed` is null
- **THEN** the result SHALL be empty
