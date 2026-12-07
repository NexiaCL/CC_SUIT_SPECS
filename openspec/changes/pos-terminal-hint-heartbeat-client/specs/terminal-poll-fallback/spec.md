# Capability: terminal-poll-fallback

The derived poll interval and the budget rule of doc 3 section 6.12 on the terminal. Design D3. The same shared function and vector file as P17 (`branch-propagation-budget`).

## ADDED Requirements

### Requirement: The shared budget function is imported
The client SHALL import `propagationBudget`, `maxTerminalPollSeconds` and `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core` (S-1 amendment A-13, E5 D16) and SHALL NOT contain its own implementation, its own `timing.ts` or its own vector table in code. Its tests SHALL run every row of `contracts/sync-v1/propagation-budget.vectors.json` against the imported functions, the same file that P17 runs.

#### Scenario: The shared vectors
- **WHEN** the test reads the vector file and runs the 5 `propagationBudget` rows and the 3 `maxTerminalPollSeconds` rows
- **THEN** every result SHALL equal the `expected` of its row (total 17 ok slack 3; 25 not ok shortfall 5; 20 ok slack 0; 21 not ok shortfall 1; 10 ok slack 10; maximum terminal poll 8, 15 and 0)

#### Scenario: Invalid terms
- **WHEN** the rows of the section `invalid` run
- **THEN** each SHALL throw `RangeError` naming the term, as the file states

#### Scenario: No second implementation
- **WHEN** a test scans `packages/sync-core/src/hint` for a function that sums poll, pull-and-apply and margin terms, and for a file `timing.ts`
- **THEN** it SHALL find none, and the code that checks the configuration SHALL import `propagationBudget` from the shared contract module

### Requirement: Configuration is rejected when it breaks the rule
The client constructor SHALL check the configured terminal poll interval with `propagationBudget` and the assumed branch values (0 for both branch terms in direct mode), and SHALL throw `POLL_BUDGET_EXCEEDED` naming `K4_POLL_SECONDS` when it fails. The terminal feature SHALL show the text `fleet.config.error` in place of the chip in that case.

#### Scenario: Defaults accepted
- **WHEN** the client is built with the defaults in LAN mode and in direct mode
- **THEN** it SHALL start and report slack 3 and 10

#### Scenario: Interval of 9 refused in LAN mode
- **WHEN** `K4_POLL_SECONDS` is 9 in LAN mode (9 + 2 + 5 + 2 + 3 = 21)
- **THEN** the constructor SHALL throw naming `K4_POLL_SECONDS` with shortfall 1, while the same 9 in direct mode (9 + 2 + 3 = 14) SHALL be accepted

#### Scenario: Error text
- **WHEN** the configuration is refused
- **THEN** the feature SHALL render `fleet.config.error` in es-CL and en

### Requirement: Poll scheduler
The scheduler SHALL call `FeedPuller.pullNow()` every `K4_POLL_SECONDS` with a jitter of plus or minus 10 percent, in both modes and whether or not a hint loop runs, and SHALL not start a pull while one is running.

#### Scenario: Poll without any hint
- **WHEN** no hint arrives for 30 s with the interval 5 and the random source at 0.5 (no jitter)
- **THEN** `pullNow()` SHALL be called at 5, 10, 15, 20, 25 and 30 s

#### Scenario: Jitter bounds
- **WHEN** the random source returns 0 and 1
- **THEN** the interval SHALL be 4,500 ms and 5,500 ms

#### Scenario: Pull in progress
- **WHEN** a poll tick falls during a pull
- **THEN** no second concurrent pull SHALL start

### Requirement: Hint-down scenario
With the hint loop disabled the worst-case delay from a master change to the apply on the terminal SHALL be the poll interval plus the pull and apply time, checked in a fake-clock simulation.

#### Scenario: Simulation
- **WHEN** a change lands at a random offset within a 5 s interval over 1,000 seeded runs with pull and apply of 2 s
- **THEN** the maximum delay SHALL be at most 7 s (5 + 2) and the share within 20 s SHALL be 100 percent
