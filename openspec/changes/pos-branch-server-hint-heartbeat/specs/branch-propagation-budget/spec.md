# Capability: branch-propagation-budget

The poll rule of doc 3 section 6.12 as a startup check over the shared function, the step recorder, and the in-process acceptance of the branch share of the 20 seconds. Design D5.

## ADDED Requirements

### Requirement: The poll budget rule is the shared function
The service SHALL evaluate the poll rule with `propagationBudget` imported from `@cc-suit/sync-core` (S-1 amendment A-13, E5 D16) and SHALL NOT contain its own implementation of the rule or its own table of vectors in code. Its tests SHALL run every row of `contracts/sync-v1/propagation-budget.vectors.json` (sections `propagationBudget`, `maxTerminalPollSeconds` and `invalid`) against the imported functions.

#### Scenario: Shared vectors
- **WHEN** the test reads the vector file and runs the 5 `propagationBudget` rows with target 20
- **THEN** the results SHALL be: total 17 ok slack 3; total 25 not ok shortfall 5; total 20 ok slack 0; total 21 not ok shortfall 1; total 10 ok slack 10, equal to the `expected` of each row

#### Scenario: Invalid inputs
- **WHEN** the rows of the section `invalid` run
- **THEN** each SHALL throw `RangeError` naming the term, as the file states

#### Scenario: No second implementation
- **WHEN** a test scans `services/branch-server/src` for a function that sums `branchPoll`, `terminalPoll` and `margin` terms, and for a file named `budget.ts` under `extensions/propagation`
- **THEN** it SHALL find none, and `src/extensions/propagation` SHALL import `propagationBudget` and `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core`

### Requirement: Rejected configuration
At start the service SHALL call `propagationBudget` with `K4_POLL_SECONDS`, `PULL_APPLY_BUDGET_SECONDS` (both pull-and-apply terms), `ASSUMED_TERMINAL_POLL_SECONDS`, `BUDGET_MARGIN_SECONDS` and `PROPAGATION_TARGET_SECONDS` (20), and SHALL exit when it is not ok with a message that names the 4 variables, the total and the shortfall.

#### Scenario: Defaults start
- **WHEN** the service starts with the defaults
- **THEN** it SHALL start and log `poll_budget total=17 slack=3`

#### Scenario: Slow poll refused
- **WHEN** `K4_POLL_SECONDS` is 9 with the other defaults (total 9 + 2 + 5 + 2 + 3 = 21)
- **THEN** the process SHALL exit naming `K4_POLL_SECONDS` with shortfall 1

### Requirement: Step recorder
For each rise of the branch cursor the service SHALL emit one log line `propagation seq=<n> hintToPullMs=<n> pullToApplyMs=<n> applyToLanMs=<n> source=hint|poll` (numbers and the source only; `hintToPullMs` is omitted for `poll`), measured on a monotonic clock, and keep the last 200 samples in memory.

#### Scenario: Line content
- **WHEN** a hint arrives, the pull starts after 20 ms, the apply finishes 300 ms later and the LAN release follows after 10 ms (fake monotonic clock)
- **THEN** the line SHALL read `propagation seq=<n> hintToPullMs=20 pullToApplyMs=300 applyToLanMs=10 source=hint`

#### Scenario: Poll-driven
- **WHEN** the rise comes from the poll
- **THEN** the line SHALL have `source=poll` and no `hintToPullMs`

#### Scenario: Ring size
- **WHEN** 250 rises happen
- **THEN** the buffer SHALL hold the last 200

#### Scenario: Nothing sensitive
- **WHEN** the lines are scanned
- **THEN** they SHALL contain no token, no tenant or store id and no body

### Requirement: In-process acceptance of the branch share
With a fake gateway server, a fake master answering in 50 ms, real timers and one waiting LAN client, the time from the hint frame leaving the fake gateway to the hint arriving at the LAN client SHALL be at most 1,000 ms (placeholder, labelled), and SHALL in any case be within the doc budget: pull and apply at most 6,000 ms, LAN release at most 1,000 ms after the apply. The test SHALL record p50, p95 and maximum over 30 runs in the report.

#### Scenario: Hint path
- **WHEN** the fake gateway sends a hint for a new seq and the master serves one delta page
- **THEN** the LAN client SHALL receive the hint within 1,000 ms in each of 30 runs

#### Scenario: Poll fallback
- **WHEN** the socket is down and the master head moves
- **THEN** the LAN client SHALL receive the hint within `K4_POLL_SECONDS` plus 1,000 ms (6,000 ms with the defaults), measured with real timers over 5 runs

#### Scenario: Gateway restart mid-run
- **WHEN** the fake gateway closes the connection and accepts again after 2 s
- **THEN** the socket SHALL reconnect within the backoff ceiling and the current hint sent on connect SHALL reach the LAN client when the cursor is behind
